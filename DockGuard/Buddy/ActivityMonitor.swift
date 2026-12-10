import CoreGraphics

/// 키 입력·클릭 **횟수**만 읽는다 (무엇을 눌렀는지는 보지 않음).
/// - 키: 입력 모니터링 권한이 있으면 `KeyPressTap`이 누른 순간마다 센 수, 없으면 macOS 누적 횟수
///   (누적 횟수는 0.5초마다 묶여 올라가서 앞발이 키와 딱 맞지는 않음).
/// - 클릭: macOS가 로그인한 뒤부터 세는 누적 횟수(`CGEventSource.counterForEventType`).
nonisolated struct ActivityMonitor: Sendable {
    private var lastKeys: UInt64
    private var lastKeysFromTap: Bool
    private var lastClicks: UInt32

    init() {
        (lastKeys, lastKeysFromTap) = Self.keys()
        lastClicks = Self.clicks()
    }

    /// 키를 누른 순간을 받고 있는지 (진단 정보용)
    var isPrecise: Bool { lastKeysFromTap }

    /// 지난번 읽은 뒤로 늘어난 키 입력·클릭 수
    mutating func read() -> (keys: Int, clicks: Int) {
        let (keys, fromTap) = Self.keys(), clicks = Self.clicks()
        defer { lastKeys = keys; lastKeysFromTap = fromTap; lastClicks = clicks }
        // 세는 곳이 바뀐 순간(탭이 켜지거나 꺼짐)은 두 수를 비교할 수 없으니 0으로 본다
        let keyDelta = fromTap == lastKeysFromTap ? Self.delta(from: lastKeys, to: keys) : 0
        return (keyDelta, Self.delta(from: lastClicks, to: clicks))
    }

    static func delta(from old: UInt64, to new: UInt64) -> Int {
        new >= old ? Int(clamping: new - old) : 0
    }

    /// 누적 횟수가 줄었으면(다시 로그인 등으로 처음부터 셈) 0으로 본다.
    static func delta(from old: UInt32, to new: UInt32) -> Int {
        new >= old ? Int(new - old) : 0
    }

    private static func keys() -> (UInt64, fromTap: Bool) {
        if KeyPressTap.isActive { return (KeyPressTap.count.load(ordering: .relaxed), true) }
        return (UInt64(CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)), false)
    }

    private static func clicks() -> UInt32 {
        let state = CGEventSourceStateID.combinedSessionState
        return CGEventSource.counterForEventType(state, eventType: .leftMouseDown)
            &+ CGEventSource.counterForEventType(state, eventType: .rightMouseDown)
    }
}
