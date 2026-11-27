import CoreGraphics
import Foundation
import Synchronization

/// 막을 아래쪽 변 구간 (CG 전역 좌표, 단위 pt). 이 변 바로 아래에는 다른 모니터가 없다.
nonisolated struct BlockedEdge: Sendable, Equatable {
    /// 모니터 아래 변의 y (= CGDisplayBounds.maxY)
    let edgeY: Double
    let minX: Double
    let maxX: Double
}

nonisolated enum TapState: Int, Sendable {
    case stopped, starting, running, failed
}

/// 이벤트 탭으로 커서가 막을 구간의 아래 끝에 닿지 못하게 한다.
///
/// - 탭은 전용 스레드 + 자체 RunLoop에서 돈다. 콜백은 그 스레드에서만 실행된다.
/// - 막을 구간(`edges`)은 메인 스레드에서 미리 계산해 넣고, 콜백은 읽기만 한다.
/// - 시스템이 탭을 끄면(시간 초과 등) 콜백에서 바로 다시 켜고, `healthCheck()`로도 주기적으로 확인한다.
/// - 탭의 상태·세대 번호·핸들은 `control` 잠금 하나로만 바꾼다 (start/stop/스레드 종료가 겹쳐도 어긋나지 않게).
nonisolated enum CursorGuard {
    /// 현재 막을 구간 (메인 스레드에서 쓰고, 탭 스레드에서 읽는다)
    static let edges = Mutex<[BlockedEdge]>([])
    /// 마지막 줄(edgeY - 1 ~ edgeY)에서 추가로 띄울 거리 (pt). 기본 1, 설정 `edgeMargin`으로 바꿀 수 있다.
    static let defaultMargin: Double = 1
    static let marginRange: ClosedRange<Double> = 0...20
    static let margin = Mutex<Double>(defaultMargin)

    static let enabled = Atomic<Bool>(true)
    static let eventCount = Atomic<Int>(0)
    static let blockCount = Atomic<Int>(0)
    static let reenableCount = Atomic<Int>(0)
    static let restartCount = Atomic<Int>(0)

    /// 동작 중인 탭과 그 스레드의 RunLoop.
    /// CFMachPort·CFRunLoop의 invalidate/stop/tapEnable은 다른 스레드에서 불러도 안전하다.
    private struct TapHandle: @unchecked Sendable {
        let port: CFMachPort
        let runLoop: CFRunLoop
    }

    private struct Control: Sendable {
        var state: TapState = .stopped
        /// start()·stop()마다 1씩 늘어난다. 자기 세대가 아닌 탭 스레드는 상태를 건드리지 않는다.
        var generation = 0
        var handle: TapHandle?
    }
    private static let control = Mutex(Control())

    static var state: TapState {
        control.withLock { $0.state }
    }

    // MARK: - 커서 위치 계산 (순수 함수)

    /// 막아야 하는 위치면 고친 위치를, 아니면 nil을 돌려준다.
    static func clamped(_ p: CGPoint, edges: [BlockedEdge], margin: Double = defaultMargin) -> CGPoint? {
        for e in edges where p.x >= e.minX && p.x < e.maxX {
            let limitY = e.edgeY - 1 - margin
            if p.y > limitY && p.y < e.edgeY + 2 {
                return CGPoint(x: p.x, y: limitY)
            }
        }
        return nil
    }

    // MARK: - 시작 · 중지 · 점검

    /// 이벤트 탭을 전용 스레드에서 시작한다. 중지 상태가 아니면 아무것도 하지 않는다.
    static func start() {
        let myGeneration = control.withLock { c -> Int? in
            guard c.state == .stopped else { return nil }
            c.state = .starting
            c.generation += 1
            return c.generation
        }
        guard let myGeneration else { return }

        // 워프 뒤 기본 0.25초 동안 로컬 입력이 무시되는 것을 없앤다.
        if let source = CGEventSource(stateID: .combinedSessionState) {
            source.localEventsSuppressionInterval = 0
        }

        let thread = Thread {
            runTap(generation: myGeneration)
        }
        thread.name = "DockGuard.EventTap"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// 이벤트 탭을 끄고 스레드를 끝낸다. 권한이 사라졌을 때 바로 불러야
    /// 권한 없는 탭이 입력을 붙잡는 일을 피할 수 있다.
    static func stop() {
        control.withLock { c in
            if let h = c.handle {
                CGEvent.tapEnable(tap: h.port, enable: false)
                CFMachPortInvalidate(h.port)
                CFRunLoopStop(h.runLoop)
            }
            c.handle = nil
            c.generation += 1  // 시작 중이거나 끝나는 옛 스레드는 이제 상태를 건드리지 못한다
            c.state = .stopped
        }
    }

    /// 탭이 살아 있는지 확인한다 (주기적으로, 그리고 잠자기에서 깨어났을 때).
    /// - 꺼져 있으면 다시 켠다.
    /// - 탭이 무효가 됐거나 "동작 중"인데 탭이 없으면 중지 상태로 만든다 → 호출한 쪽이 start()로 다시 만든다.
    static func healthCheck() {
        let dead = control.withLock { c -> Bool in
            guard c.state == .running else { return false }  // 시작 중이면 스레드가 곧 결과를 낸다
            if let h = c.handle, CFMachPortIsValid(h.port) {
                if !CGEvent.tapIsEnabled(tap: h.port) {
                    CGEvent.tapEnable(tap: h.port, enable: true)
                    reenableCount.add(1, ordering: .relaxed)
                    Log.tap.notice("점검: 꺼진 탭 다시 켬")
                }
                return false
            }
            if let h = c.handle { CFRunLoopStop(h.runLoop) }
            c.handle = nil
            c.generation += 1
            c.state = .stopped
            return true
        }
        if dead {
            restartCount.add(1, ordering: .relaxed)
            Log.tap.error("점검: 탭이 없거나 무효가 됨 → 다시 만듦")
        }
    }

    // MARK: - 탭 스레드

    private static func runTap(generation myGeneration: Int) {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                CursorGuard.process(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: nil
        ) else {
            control.withLock { c in
                if c.generation == myGeneration { c.state = .failed }
            }
            Log.tap.error("이벤트 탭 생성 실패 (손쉬운 사용 권한 확인)")
            return
        }

        let runLoop = CFRunLoopGetCurrent()!
        let runLoopSource = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(runLoop, runLoopSource, .commonModes)

        // 핸들 등록과 "동작 중" 표시를 한 번에 한다. 그사이 stop()이 불렸으면 시작하지 않는다.
        let stillCurrent = control.withLock { c -> Bool in
            guard c.generation == myGeneration else { return false }
            c.handle = TapHandle(port: tap, runLoop: runLoop)
            c.state = .running
            CGEvent.tapEnable(tap: tap, enable: true)
            return true
        }
        guard stillCurrent else {
            CFMachPortInvalidate(tap)
            return
        }
        Log.tap.notice("이벤트 탭 시작 (#\(myGeneration, privacy: .public))")

        CFRunLoopRun()  // stop()·healthCheck()가 멈추거나 탭이 무효가 될 때까지 여기서 돈다

        CFRunLoopRemoveSource(runLoop, runLoopSource, .commonModes)
        control.withLock { c in
            // 아직 내 세대면 누가 멈춘 게 아니라 스스로 끝난 것 → 정리해서 다시 만들 수 있게 한다
            if c.generation == myGeneration {
                c.handle = nil
                c.state = .stopped
            }
        }
        CFMachPortInvalidate(tap)
        Log.tap.notice("이벤트 탭 끝 (#\(myGeneration, privacy: .public))")
    }

    private static func process(type: CGEventType, event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            control.withLock { if let h = $0.handle { CGEvent.tapEnable(tap: h.port, enable: true) } }
            reenableCount.add(1, ordering: .relaxed)
            Log.tap.notice("이벤트 탭 다시 켬 (type \(type.rawValue, privacy: .public))")
            return
        default:
            break
        }

        eventCount.add(1, ordering: .relaxed)
        guard enabled.load(ordering: .relaxed) else { return }
        let location = event.location
        let currentMargin = margin.withLock { $0 }
        guard let fixed = edges.withLock({ clamped(location, edges: $0, margin: currentMargin) }) else { return }

        // 위치만 고친다. 마우스-커서 연결 상태(CGAssociateMouseAndMouseCursorPosition)는 건드리지 않는다:
        // 게임·원격 데스크톱·가상 머신이 마우스를 붙잡으려고 일부러 끊어 둔 연결을 되돌리면 안 된다.
        event.location = fixed
        CGWarpMouseCursorPosition(fixed)
        blockCount.add(1, ordering: .relaxed)
    }
}
