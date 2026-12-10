import Foundation

// MARK: - ③ 키캡 톡톡 (뽁뽁이)

/// 두드리는 물건(키보드·피아노·드럼·다다미)의 자리를 클릭해 하나씩 "터뜨리는" 놀이 (PLAN.md 13, 19).
/// 누른 자리는 불이 켜진 채로 남고, 다 누르면 축하한 뒤 처음부터. 한동안 안 누르면 저절로 꺼진다.
nonisolated struct KeyPad: Sendable {
    /// 미니 키보드의 키 배치 (`KeyboardProp`)
    static let rows = 2, cols = 5
    /// 마지막으로 누른 뒤 이만큼 지나면 켜진 자리를 모두 끈다
    static let resetAfter: TimeInterval = 30

    enum Press: Equatable, Sendable {
        /// 새로 켬 (몇 개째인지)
        case popped(count: Int)
        /// 이미 켜진 자리를 다시 누름 (세지 않음)
        case again
        /// 마지막 자리까지 다 켬 → 축하하고 처음부터
        case completed
    }

    /// 자리 수 (물건마다 다름)
    let count: Int
    private(set) var popped: Set<Int> = []
    private var lastPress: Date?

    init(count: Int = KeyPad.rows * KeyPad.cols) {
        self.count = max(count, 1)
    }

    mutating func press(_ index: Int, now: Date) -> Press {
        lastPress = now
        guard (0..<count).contains(index), !popped.contains(index) else { return .again }
        popped.insert(index)
        if popped.count == count {
            popped = []
            return .completed
        }
        return .popped(count: popped.count)
    }

    /// 오래 안 눌렀으면 모두 끈다. 껐으면 true.
    mutating func expireIfIdle(now: Date) -> Bool {
        guard !popped.isEmpty, let lastPress, now.timeIntervalSince(lastPress) >= Self.resetAfter else { return false }
        popped = []
        return true
    }
}

// MARK: - ⑦ AI 에이전트 알림

/// 다른 프로그램(예: Claude Code 훅)이 `open -g "dockguard://buddy/done"`으로 보내는 신호.
/// 정해 둔 주소만 받고, 주소에 든 글자를 화면에 그대로 띄우지 않는다.
nonisolated enum BuddySignal: String, CaseIterable, Sendable {
    /// 에이전트가 일을 시작함 → 기다리는 동안 생각 중 표시
    case working
    /// 에이전트가 일을 마침 → 펄쩍 뛰며 "다 됐어요!"
    case done
    /// 에이전트가 사용자의 확인(권한 등)을 기다림 → "확인해 주세요!"
    case attention

    static let scheme = "dockguard"
    static let host = "buddy"

    /// `dockguard://buddy/<신호>`만 받는다. 대소문자·끝의 `/`·쿼리는 상관없고, 그 밖의 주소는 nil.
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, url.host()?.lowercased() == Self.host else { return nil }
        let parts = url.path().split(separator: "/")
        guard parts.count == 1, let signal = Self(rawValue: parts[0].lowercased()) else { return nil }
        self = signal
    }

    var url: URL { URL(string: "\(Self.scheme)://\(Self.host)/\(rawValue)")! }
}

/// 에이전트가 일하는 중인지 기억한다. 끝 신호를 못 받아도 `workingTimeout` 뒤에는 저절로 그만 기다린다.
nonisolated struct AgentWatch: Sendable {
    static let workingTimeout: TimeInterval = 30 * 60

    private(set) var workingSince: Date?
    var isWorking: Bool { workingSince != nil }

    /// 신호를 받는다. 기다림 표시가 바뀌었으면 true.
    @discardableResult
    mutating func receive(_ signal: BuddySignal, now: Date) -> Bool {
        let was = isWorking
        switch signal {
        case .working: workingSince = now
        case .done: workingSince = nil
        case .attention: break   // 확인을 받으면 에이전트는 이어서 일하므로 기다림은 그대로
        }
        return was != isWorking
    }

    /// 너무 오래 끝 신호가 없으면 그만 기다린다. 바뀌었으면 true.
    mutating func expire(now: Date) -> Bool {
        guard let since = workingSince, now.timeIntervalSince(since) >= Self.workingTimeout else { return false }
        workingSince = nil
        return true
    }
}

/// "다 됐어요!" 말풍선을 얼마나 띄워 둘지: 최소 `minimum`은 보이고, 그 뒤 사용자가 입력하면(돌아오면) 닫는다.
nonisolated struct StickyBubble: Sendable {
    static let minimum: TimeInterval = 4
    static let maximum: TimeInterval = 10 * 60

    private(set) var shownAt: Date?
    var isShown: Bool { shownAt != nil }

    mutating func show(now: Date) { shownAt = now }
    mutating func dismiss() { shownAt = nil }

    /// 입력을 확인할 때마다: 닫아야 하면 true (그리고 닫힌 상태로)
    mutating func shouldDismiss(input: Bool, now: Date) -> Bool {
        guard let shownAt else { return false }
        let age = now.timeIntervalSince(shownAt)
        guard age >= Self.maximum || (input && age >= Self.minimum) else { return false }
        self.shownAt = nil
        return true
    }
}
