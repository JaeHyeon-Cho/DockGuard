import CoreGraphics
import Foundation
import Synchronization

/// Dock 친구가 키를 누른 **순간**을 받는다 (PLAN.md 13).
///
/// macOS의 누적 횟수(`CGEventSource.counterForEventType`)는 0.5초마다 몇 개씩 묶여서 올라가서
/// (2026-12-10 측정: 키 76번이 정확히 500ms 간격 16번에 나뉘어 올라감) 앞발이 키와 따로 놀았다.
/// 그래서 입력 모니터링 권한이 있으면 **듣기 전용** 이벤트 탭으로 keyDown을 받아 횟수만 센다.
/// - 어떤 키인지(키 코드·글자)는 읽지 않는다. 콜백은 숫자 하나만 올린다.
/// - 듣기 전용이라 입력을 바꾸거나 막거나 늦추지 않는다.
/// - 권한이 없거나 탭을 못 만들면 `isActive`가 false → `ActivityMonitor`가 누적 횟수로 돌아간다.
nonisolated enum KeyPressTap {
    /// 탭이 받은 키 누름 수 (켠 뒤로)
    static let count = Atomic<UInt64>(0)

    private struct Handle: @unchecked Sendable {
        let port: CFMachPort
        let runLoop: CFRunLoop
    }
    private static let handle = Mutex<Handle?>(nil)
    private static let starting = Atomic<Bool>(false)

    /// 탭이 동작 중인지
    static var isActive: Bool {
        handle.withLock { h in h.map { CGEvent.tapIsEnabled(tap: $0.port) } ?? false }
    }

    /// 입력 모니터링 권한이 있는지 (묻지 않음)
    static var hasPermission: Bool { CGPreflightListenEventAccess() }

    /// 권한을 묻는다. 시스템이 처음 한 번만 창을 띄우고, 그 뒤로는 묻지 않고 결과만 돌려준다.
    @discardableResult
    static func requestPermission() -> Bool { CGRequestListenEventAccess() }

    /// 권한이 있으면 탭을 전용 스레드에서 시작한다. 이미 동작 중이거나 시작 중이면 아무것도 하지 않는다.
    static func start() {
        guard hasPermission, !isActive else { return }
        guard starting.compareExchange(expected: false, desired: true, ordering: .acquiringAndReleasing).exchanged else { return }
        let thread = Thread { run() }
        thread.name = "DockGuard.KeyPressTap"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    static func stop() {
        guard let h = handle.withLock({ h -> Handle? in defer { h = nil }; return h }) else { return }
        CGEvent.tapEnable(tap: h.port, enable: false)
        CFRunLoopStop(h.runLoop)
    }

    private static func run() {
        let mask = CGEventMask(1) << CGEventType.keyDown.rawValue
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .tailAppendEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                switch type {
                case .keyDown:
                    // 키를 누르고 있어 자동 반복되는 입력은 세지 않는다 (키 코드는 읽지 않음)
                    if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                        KeyPressTap.count.add(1, ordering: .relaxed)
                    }
                case .tapDisabledByTimeout, .tapDisabledByUserInput:
                    KeyPressTap.reenable()
                default:
                    break
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: nil
        ) else {
            starting.store(false, ordering: .releasing)
            Log.app.error("키 입력 탭 생성 실패 → 누적 횟수로 봄")
            return
        }
        let runLoop = CFRunLoopGetCurrent()!
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(runLoop, source, .commonModes)
        handle.withLock { $0 = Handle(port: port, runLoop: runLoop) }
        CGEvent.tapEnable(tap: port, enable: true)
        starting.store(false, ordering: .releasing)
        Log.app.notice("키 입력 탭 시작 (횟수만 셈)")

        CFRunLoopRun()

        CFRunLoopRemoveSource(runLoop, source, .commonModes)
        CFMachPortInvalidate(port)
        Log.app.notice("키 입력 탭 끝")
    }

    private static func reenable() {
        handle.withLock { h in if let h { CGEvent.tapEnable(tap: h.port, enable: true) } }
    }
}
