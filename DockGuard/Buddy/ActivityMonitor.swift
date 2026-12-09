import CoreGraphics

/// 키 입력·클릭 **횟수**만 읽는다 (무엇을 눌렀는지는 보지 않음, 권한 불필요).
/// macOS가 로그인한 뒤부터 세는 누적 횟수(`CGEventSource.counterForEventType`)의 변화를 본다.
nonisolated struct ActivityMonitor: Sendable {
    private var lastKeys: UInt32
    private var lastClicks: UInt32

    init() {
        lastKeys = Self.keys()
        lastClicks = Self.clicks()
    }

    /// 지난번 읽은 뒤로 늘어난 키 입력·클릭 수
    mutating func read() -> (keys: Int, clicks: Int) {
        let keys = Self.keys(), clicks = Self.clicks()
        defer { lastKeys = keys; lastClicks = clicks }
        return (Self.delta(from: lastKeys, to: keys), Self.delta(from: lastClicks, to: clicks))
    }

    /// 누적 횟수가 줄었으면(다시 로그인 등으로 처음부터 셈) 0으로 본다.
    static func delta(from old: UInt32, to new: UInt32) -> Int {
        new >= old ? Int(new - old) : 0
    }

    private static func keys() -> UInt32 {
        CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
    }

    private static func clicks() -> UInt32 {
        let state = CGEventSourceStateID.combinedSessionState
        return CGEventSource.counterForEventType(state, eventType: .leftMouseDown)
            &+ CGEventSource.counterForEventType(state, eventType: .rightMouseDown)
    }
}
