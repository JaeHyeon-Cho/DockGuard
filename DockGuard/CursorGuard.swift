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

/// 이벤트 탭의 상태·세대 번호·핸들을 다루는 순수 타입 (잠금 안에서만 쓴다).
///
/// 세대 번호는 start()·stop()·죽은 탭 정리 때마다 1씩 늘어난다. 탭 스레드는 자기가 시작할 때 받은
/// 세대 번호를 들고 있다가, 그 번호가 아직 현재 세대일 때만 상태를 바꾼다.
/// → 시작 중에 stop()이 끼어들거나, 끝나는 옛 스레드가 새 탭의 상태를 덮어쓰는 일을 막는다.
/// 실제 탭(CFMachPort 등)에 대한 동작은 호출한 쪽이 돌려받은 핸들로 잠금 밖에서 한다.
nonisolated struct TapControl<Handle: Sendable>: Sendable {
    private(set) var state: TapState = .stopped
    private(set) var generation = 0
    private(set) var handle: Handle?

    enum Health { case notRunning, alive(Handle), dead(Handle?) }

    /// 중지 상태면 "시작 중"으로 바꾸고 새 세대 번호를 준다. 아니면 nil (이미 시작했거나 실패 상태).
    mutating func beginStart() -> Int? {
        guard state == .stopped else { return nil }
        state = .starting
        generation += 1
        return generation
    }

    /// 탭을 만든 스레드가 핸들을 등록한다. 그사이 stop() 등으로 세대가 바뀌었으면 false (만든 탭은 버려야 함).
    mutating func attach(_ h: Handle, generation g: Int) -> Bool {
        guard g == generation else { return false }
        handle = h
        state = .running
        return true
    }

    /// 탭을 만들지 못함. 현재 세대일 때만 "실패"로 표시한다.
    mutating func fail(generation g: Int) {
        if g == generation { state = .failed }
    }

    /// 무조건 중지. 정리해야 할 핸들이 있으면 돌려준다.
    mutating func stop() -> Handle? {
        let old = handle
        handle = nil
        generation += 1
        state = .stopped
        return old
    }

    /// 탭 스레드의 RunLoop가 끝남. 아직 내 세대면(누가 멈춘 게 아니라 스스로 끝남) 다시 만들 수 있게 중지로.
    mutating func threadEnded(generation g: Int) {
        guard g == generation else { return }
        handle = nil
        state = .stopped
    }

    /// 동작 중인 탭 점검. 핸들이 없거나 `isAlive`가 false면 죽은 것으로 보고 중지로 바꾼다.
    mutating func checkHealth(isAlive: (Handle) -> Bool) -> Health {
        guard state == .running else { return .notRunning }  // 시작 중이면 스레드가 곧 결과를 낸다
        if let h = handle, isAlive(h) { return .alive(h) }
        return .dead(stop())
    }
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
    /// Dock을 옮기는 동안 잠시 막지 않음. `enabled`(사용자 설정)와 따로 둬서 서로 덮어쓰지 않게 한다.
    static let paused = Atomic<Bool>(false)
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

    private static let control = Mutex(TapControl<TapHandle>())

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
        guard let myGeneration = control.withLock({ $0.beginStart() }) else { return }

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
        // 세대가 바뀌므로, 시작 중이거나 끝나는 옛 스레드는 이제 상태를 건드리지 못한다.
        guard let h = control.withLock({ $0.stop() }) else { return }
        CGEvent.tapEnable(tap: h.port, enable: false)
        CFMachPortInvalidate(h.port)
        CFRunLoopStop(h.runLoop)
    }

    /// 탭이 살아 있는지 확인한다 (주기적으로, 그리고 잠자기에서 깨어났을 때).
    /// - 꺼져 있으면 다시 켠다.
    /// - 탭이 무효가 됐거나 "동작 중"인데 탭이 없으면 중지 상태로 만든다 → 호출한 쪽이 start()로 다시 만든다.
    static func healthCheck() {
        switch control.withLock({ $0.checkHealth { CFMachPortIsValid($0.port) } }) {
        case .notRunning:
            break
        case .alive(let h):
            if !CGEvent.tapIsEnabled(tap: h.port) {
                CGEvent.tapEnable(tap: h.port, enable: true)
                reenableCount.add(1, ordering: .relaxed)
                Log.tap.notice("점검: 꺼진 탭 다시 켬")
            }
        case .dead(let h):
            if let h { CFRunLoopStop(h.runLoop) }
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
            control.withLock { $0.fail(generation: myGeneration) }
            Log.tap.error("이벤트 탭 생성 실패 (손쉬운 사용 권한 확인)")
            return
        }

        let runLoop = CFRunLoopGetCurrent()!
        let runLoopSource = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(runLoop, runLoopSource, .commonModes)

        // 핸들 등록과 "동작 중" 표시를 한 번에 한다. 그사이 stop()이 불렸으면 시작하지 않는다.
        let stillCurrent = control.withLock { c -> Bool in
            guard c.attach(TapHandle(port: tap, runLoop: runLoop), generation: myGeneration) else { return false }
            CGEvent.tapEnable(tap: tap, enable: true)  // 잠금 안에서 켜서 stop()과 엇갈리지 않게
            return true
        }
        guard stillCurrent else {
            CFMachPortInvalidate(tap)
            return
        }
        Log.tap.notice("이벤트 탭 시작 (#\(myGeneration, privacy: .public))")

        CFRunLoopRun()  // stop()·healthCheck()가 멈추거나 탭이 무효가 될 때까지 여기서 돈다

        CFRunLoopRemoveSource(runLoop, runLoopSource, .commonModes)
        control.withLock { $0.threadEnded(generation: myGeneration) }
        CFMachPortInvalidate(tap)
        Log.tap.notice("이벤트 탭 끝 (#\(myGeneration, privacy: .public))")
    }

    private static func process(type: CGEventType, event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let h = control.withLock({ $0.handle }) { CGEvent.tapEnable(tap: h.port, enable: true) }
            reenableCount.add(1, ordering: .relaxed)
            Log.tap.notice("이벤트 탭 다시 켬 (type \(type.rawValue, privacy: .public))")
            return
        default:
            break
        }

        eventCount.add(1, ordering: .relaxed)
        guard enabled.load(ordering: .relaxed), !paused.load(ordering: .relaxed) else { return }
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
