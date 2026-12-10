import Foundation

/// Dock 친구의 기분
nonisolated enum BuddyMood: String, Sendable, CaseIterable {
    /// 평소 (숨쉬기·깜빡임)
    case idle
    /// 신남 — 타이핑하는 동안 (키를 누르면 바로, 멈추면 `typingHold` 뒤 평소로)
    case excited
    /// 졸림 — 오랫동안 입력이 없을 때
    case sleepy
    /// 놀람 — 친구를 클릭했을 때 잠깐
    case surprised
}

/// 타이핑 세기 (신남일 때만 의미 있음)
nonisolated enum BuddyHeat: Int, Sendable, Comparable {
    /// 보통 타이핑
    case normal = 0
    /// 빠름 — 집중한 표정, 땀, 속도선
    case fast = 1
    /// 폭발 — 등 뒤 불꽃
    case blazing = 2

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// 입력 횟수 변화와 시간으로 기분을 정하는 순수 상태 기계 (PLAN.md 11.5).
/// 실제 시간·입력을 넣어 주는 쪽은 `BuddyController`. 여기서는 시계를 직접 읽지 않아 테스트하기 쉽다.
nonisolated struct BuddyBrain: Sendable {
    /// 마지막 키 입력 뒤 이 시간이 지나면 신남 → 평소 (타이핑을 멈추면 바로 멈추게)
    static let typingHold: TimeInterval = 0.4
    /// 타이핑 세기를 잴 때 보는 최근 시간. 길수록 잠깐 몰아치는 걸로는 세기가 오르지 않는다.
    static let heatWindow: TimeInterval = 3
    /// 빠름이 되는 빠르기 (초당 키 입력, `heatWindow` 평균) — 300타/분.
    /// macOS는 한글을 자모마다 키 입력으로 세므로 영문보다 숫자가 빨리 오른다.
    static let fastRate: Double = 5
    /// 폭발(불꽃)이 되는 빠르기 — 540타/분 (2026-12-10 사용자 요청으로 7 → 10 → 9)
    static let blazingRate: Double = 9
    /// 이 시간 동안 아무 입력이 없으면 졸림
    static let sleepAfter: TimeInterval = 5 * 60
    /// 놀람이 이어지는 시간
    static let surpriseDuration: TimeInterval = 1.5

    private(set) var mood: BuddyMood = .idle
    /// 타이핑 세기. 신남이 아니면 항상 normal.
    private(set) var heat: BuddyHeat = .normal
    /// (시각, 그때 늘어난 키 입력 수) — 최근 `heatWindow` 동안만 보관
    private var recentKeys: [(time: Date, count: Int)] = []
    private var lastInput: Date
    private var lastKey: Date
    private var surprisedUntil: Date?

    init(now: Date) {
        lastInput = now
        lastKey = .distantPast
    }

    /// 입력을 확인할 때마다(`BuddyController.tickInterval`) 부른다. 늘어난 키 입력·클릭 수를 넣으면 기분이나 타이핑 세기가 바뀌었는지 돌려준다.
    @discardableResult
    mutating func update(keys: Int, clicks: Int, now: Date) -> Bool {
        if keys > 0 || clicks > 0 { lastInput = now }
        if keys > 0 {
            lastKey = now
            recentKeys.append((now, keys))
        }
        recentKeys.removeAll { now.timeIntervalSince($0.time) > Self.heatWindow }
        let moodChanged = setMood(decide(now: now))
        let newHeat = mood == .excited ? Self.heat(forRate: typingRate) : .normal
        let heatChanged = newHeat != heat
        heat = newHeat
        return moodChanged || heatChanged
    }

    /// 최근 `heatWindow` 동안의 초당 키 입력
    var typingRate: Double {
        Double(recentKeys.reduce(0) { $0 + $1.count }) / Self.heatWindow
    }

    static func heat(forRate rate: Double) -> BuddyHeat {
        rate >= blazingRate ? .blazing : rate >= fastRate ? .fast : .normal
    }

    /// 친구를 클릭함 → 잠깐 놀람
    @discardableResult
    mutating func poke(now: Date) -> Bool {
        lastInput = now
        surprisedUntil = now.addingTimeInterval(Self.surpriseDuration)
        heat = .normal
        return setMood(.surprised)
    }

    private func decide(now: Date) -> BuddyMood {
        if let until = surprisedUntil, now < until { return .surprised }
        if now.timeIntervalSince(lastInput) >= Self.sleepAfter { return .sleepy }
        if now.timeIntervalSince(lastKey) < Self.typingHold { return .excited }
        return .idle
    }

    private mutating func setMood(_ new: BuddyMood) -> Bool {
        if new != .surprised { surprisedUntil = nil }
        guard new != mood else { return false }
        mood = new
        return true
    }
}
