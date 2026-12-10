import Foundation

/// 키우기에서 펫이 한마디 하는 때 (펫마다 말투가 다름, `BuddyCharacter.nurtureLines`)
nonisolated enum BuddyNurtureEvent: String, Sendable, CaseIterable {
    /// 밥을 먹음
    case fed
    /// 똥을 치워 줌
    case cleaned
    /// 빈 밥그릇을 누름
    case noFood
    /// 출출할 때 가끔
    case peckish
    /// 굶을 때 자주
    case starving
    /// 똥이 2개 이상 쌓였을 때 가끔
    case messy
}

/// Dock 친구 키우기: 타이핑 → 토큰 → 밥 → 먹이기 → 똥 → 치우기, 굶으면 배고픔 (PLAN.md 18).
///
/// 순수 상태 기계. 시계를 직접 읽지 않고 **깨어 있던 시간**(초)만 받는다.
/// 앱이 꺼져 있거나 화면이 잠기거나 잠자기인 동안은 부르는 쪽이 시간을 넘기지 않으므로 배가 꺼지지 않는다.
/// 모든 펫이 함께 쓴다 (펫을 바꿔도 이어짐). 저장은 `Codable`.
nonisolated struct BuddyNurture: Codable, Sendable, Equatable {
    /// 밥 하나에 필요한 키 입력 수 (2026-12-10 사용자 결정)
    static let tokensPerMeal = 1_500
    /// 보관할 수 있는 밥 수. 가득 차면 토큰이 더 쌓이지 않는다.
    static let maxMeals = 5
    /// 밥 하나에 오르는 포만감
    static let mealFullness: Double = 40
    /// 깨어 있는 1시간에 줄어드는 포만감 (가득 → 0 약 8시간)
    static let decayPerHour: Double = 12
    /// 이 아래면 출출 (가끔 말풍선)
    static let peckishBelow: Double = 30
    /// 먹고 나서 똥이 나오기까지 깨어 있는 시간
    static let poopDelay: ClosedRange<TimeInterval> = 20 * 60 ... 40 * 60
    /// 화면에 쌓이는 똥 최대 수 (그 이상은 안 쌈)
    static let maxPoops = 3
    /// 처음 시작할 때 포만감
    static let startFullness: Double = 70

    enum Hunger: Sendable, Equatable {
        /// 배부름·보통
        case fine
        /// 출출 (`peckishBelow` 아래)
        case peckish
        /// 배고픔 (0) — 배고픈 얼굴, 힘없이 느린 앞발, 불꽃 없음
        case starving
    }

    /// 다음 밥까지 모은 토큰
    private(set) var tokens = 0
    /// 보관 중인 밥
    private(set) var meals = 0
    /// 포만감 0...100
    private(set) var fullness = startFullness
    /// 화면에 있는 똥
    private(set) var poops = 0
    /// 나올 똥마다 남은 깨어 있는 시간 (초)
    private(set) var pendingPoops: [TimeInterval] = []
    /// 지금까지 모은 토큰 (진단 정보용)
    private(set) var totalTokens = 0

    var hunger: Hunger {
        if fullness <= 0 { return .starving }
        return fullness < Self.peckishBelow ? .peckish : .fine
    }

    /// 다음 밥까지 진행 (0...1). 밥이 가득이면 1.
    var progress: Double {
        meals >= Self.maxMeals ? 1 : Double(tokens) / Double(Self.tokensPerMeal)
    }

    /// 다음 밥까지 남은 키 입력 수 (밥이 가득이면 0)
    var tokensToNextMeal: Int { meals >= Self.maxMeals ? 0 : Self.tokensPerMeal - tokens }

    /// 키 입력을 토큰으로 바꾼다. 새로 만들어진 밥 수를 돌려준다.
    @discardableResult
    mutating func addKeys(_ count: Int) -> Int {
        guard count > 0 else { return 0 }
        totalTokens += count
        var made = 0
        var left = count
        while left > 0, meals < Self.maxMeals {
            let take = min(left, Self.tokensPerMeal - tokens)
            tokens += take
            left -= take
            if tokens >= Self.tokensPerMeal {
                tokens = 0
                meals += 1
                made += 1
            }
        }
        if meals >= Self.maxMeals { tokens = 0 }   // 가득 차면 버림
        return made
    }

    /// 깨어 있던 시간을 넘긴다. 포만감이 줄고, 때가 된 똥이 나온다. 새로 나온 똥 수를 돌려준다.
    @discardableResult
    mutating func pass(awake seconds: TimeInterval) -> Int {
        guard seconds > 0 else { return 0 }
        fullness = max(0, fullness - Self.decayPerHour * seconds / 3600)
        var appeared = 0
        var still: [TimeInterval] = []
        for remaining in pendingPoops {
            let r = remaining - seconds
            if r <= 0 {
                if poops < Self.maxPoops { poops += 1; appeared += 1 }   // 가득이면 그냥 사라짐
            } else {
                still.append(r)
            }
        }
        pendingPoops = still
        return appeared
    }

    /// 밥을 하나 먹인다. 밥이 없으면 false. `random`(0...1)으로 똥 나올 때를 정한다 (테스트에서 고정).
    @discardableResult
    mutating func feed(random: Double = .random(in: 0...1)) -> Bool {
        guard meals > 0 else { return false }
        meals -= 1
        fullness = min(100, fullness + Self.mealFullness)
        let d = Self.poopDelay
        pendingPoops.append(d.lowerBound + (d.upperBound - d.lowerBound) * min(max(random, 0), 1))
        return true
    }

    /// 똥 하나를 치운다. 없으면 false.
    @discardableResult
    mutating func clean() -> Bool {
        guard poops > 0 else { return false }
        poops -= 1
        return true
    }

    /// 지금 조를 거리 (가장 급한 것 하나). 없으면 nil.
    var nagEvent: BuddyNurtureEvent? {
        switch hunger {
        case .starving: return .starving
        case _ where poops >= 2: return .messy
        case .peckish: return .peckish
        case .fine: return nil
        }
    }

    /// 조르는 말 사이 간격 (굶을수록 자주)
    static func nagInterval(_ event: BuddyNurtureEvent) -> TimeInterval {
        switch event {
        case .starving: 4 * 60
        case .messy: 8 * 60
        case .peckish: 12 * 60
        default: 60
        }
    }

    // MARK: 저장

    func encoded() -> Data? { try? JSONEncoder().encode(self) }

    /// 저장된 값을 읽는다. 없거나 깨졌으면 처음 상태. 범위를 벗어난 값은 바로잡는다.
    static func decoded(_ data: Data?) -> BuddyNurture {
        guard let data, var n = try? JSONDecoder().decode(BuddyNurture.self, from: data) else { return BuddyNurture() }
        n.meals = min(max(n.meals, 0), maxMeals)
        n.tokens = min(max(n.tokens, 0), tokensPerMeal - 1)
        n.fullness = min(max(n.fullness, 0), 100)
        n.poops = min(max(n.poops, 0), maxPoops)
        n.pendingPoops = n.pendingPoops.filter { $0 > 0 }.map { min($0, poopDelay.upperBound) }
        n.totalTokens = max(n.totalTokens, 0)
        return n
    }
}
