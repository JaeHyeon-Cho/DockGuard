import Foundation
import Testing
@testable import DockGuard

/// Dock 친구 키우기 (PLAN.md 18)
struct BuddyNurtureTests {
    typealias N = BuddyNurture

    @Test func 처음_상태() {
        let n = N()
        #expect(n.meals == 0 && n.tokens == 0 && n.poops == 0)
        #expect(n.fullness == N.startFullness)
        #expect(n.hunger == .fine)
        #expect(n.tokensToNextMeal == N.tokensPerMeal)
    }

    // MARK: 토큰 → 밥

    @Test func 키_1500번이면_밥_하나() {
        var n = N()
        let r1 = n.addKeys(N.tokensPerMeal - 1)
        #expect(r1 == 0)
        #expect(n.tokensToNextMeal == 1)
        let r2 = n.addKeys(1)
        #expect(r2 == 1)
        #expect(n.meals == 1 && n.tokens == 0)
    }

    @Test func 한번에_많이_들어와도_밥이_여러_개() {
        var n = N()
        let r3 = n.addKeys(N.tokensPerMeal * 2 + 10)
        #expect(r3 == 2)
        #expect(n.meals == 2 && n.tokens == 10)
        #expect(n.totalTokens == N.tokensPerMeal * 2 + 10)
    }

    @Test func 밥이_가득이면_더_안_쌓이고_토큰은_버림() {
        var n = N()
        n.addKeys(N.tokensPerMeal * N.maxMeals + 700)
        #expect(n.meals == N.maxMeals)
        #expect(n.tokens == 0)
        #expect(n.progress == 1 && n.tokensToNextMeal == 0)
        let r4 = n.addKeys(5000)
        #expect(r4 == 0)
        #expect(n.meals == N.maxMeals)
    }

    @Test func 영이나_음수는_무시() {
        var n = N()
        let r5 = n.addKeys(0)
        #expect(r5 == 0)
        let r6 = n.addKeys(-5)
        #expect(r6 == 0)
        #expect(n.totalTokens == 0)
    }

    // MARK: 배고픔

    @Test func 깨어_있는_시간만큼_배가_꺼짐() {
        var n = N()
        n.pass(awake: 3600)
        #expect(abs(n.fullness - (N.startFullness - N.decayPerHour)) < 0.0001)
    }

    @Test func 시간을_안_넘기면_배가_안_꺼짐() {
        var n = N()
        n.pass(awake: 0)
        n.pass(awake: -100)
        #expect(n.fullness == N.startFullness)
    }

    @Test func 출출_그리고_배고픔_그리고_0_아래로_안_내려감() {
        var n = N()
        n.pass(awake: (N.startFullness - N.peckishBelow + 1) / N.decayPerHour * 3600)
        #expect(n.hunger == .peckish)
        n.pass(awake: 100 * 3600)
        #expect(n.fullness == 0)
        #expect(n.hunger == .starving)
    }

    @Test func 먹이면_바로_회복하고_100을_안_넘음() {
        var n = N()
        n.pass(awake: 100 * 3600)
        n.addKeys(N.tokensPerMeal * 4)
        let r7 = n.feed(random: 0)
        #expect(r7)
        #expect(n.fullness == N.mealFullness)
        #expect(n.hunger == .fine)
        n.feed(random: 0); n.feed(random: 0); n.feed(random: 0)
        #expect(n.fullness == 100)
        #expect(n.meals == 0)
    }

    @Test func 밥이_없으면_못_먹임() {
        var n = N()
        let r8 = n.feed(random: 0)
        #expect(!r8)
        #expect(n.fullness == N.startFullness)
        #expect(n.pendingPoops.isEmpty)
    }

    // MARK: 똥

    @Test func 먹고_정해진_시간_뒤에_똥() {
        var n = N()
        n.addKeys(N.tokensPerMeal)
        n.feed(random: 0)   // 가장 이른 때
        let r9 = n.pass(awake: N.poopDelay.lowerBound - 1)
        #expect(r9 == 0)
        #expect(n.poops == 0)
        let r10 = n.pass(awake: 1)
        #expect(r10 == 1)
        #expect(n.poops == 1 && n.pendingPoops.isEmpty)
    }

    @Test func 똥_나올_때는_범위_안에서_무작위() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 3)
        n.feed(random: 0); n.feed(random: 1); n.feed(random: 0.5)
        #expect(n.pendingPoops == [N.poopDelay.lowerBound, N.poopDelay.upperBound,
                                   (N.poopDelay.lowerBound + N.poopDelay.upperBound) / 2])
    }

    @Test func 똥은_최대_3개() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 5)
        for _ in 0..<5 { n.feed(random: 0) }
        let r11 = n.pass(awake: N.poopDelay.upperBound)
        #expect(r11 == N.maxPoops)
        #expect(n.poops == N.maxPoops)
        #expect(n.pendingPoops.isEmpty)
    }

    @Test func 치우면_하나씩_줄고_없으면_false() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 2)
        n.feed(random: 0); n.feed(random: 0)
        n.pass(awake: N.poopDelay.upperBound)
        let r12 = n.clean()
        #expect(r12)
        #expect(n.poops == 1)
        let r13 = n.clean()
        #expect(r13)
        let r14 = n.clean()
        #expect(!r14)
    }

    // MARK: 저장

    @Test func 저장했다_읽으면_같음() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 2 + 123)
        n.feed(random: 0.3)
        n.pass(awake: 1234)
        #expect(N.decoded(n.encoded()) == n)
    }

    @Test func 없거나_깨진_값이면_처음_상태() {
        #expect(N.decoded(nil) == N())
        #expect(N.decoded(Data("nope".utf8)) == N())
    }

    @Test func 범위를_벗어난_값은_바로잡음() throws {
        let json = #"{"tokens":99999,"meals":42,"fullness":-7,"poops":9,"pendingPoops":[-1,999999],"totalTokens":-3}"#
        let n = N.decoded(Data(json.utf8))
        #expect(n.meals == N.maxMeals)
        #expect(n.tokens == N.tokensPerMeal - 1)
        #expect(n.fullness == 0)
        #expect(n.poops == N.maxPoops)
        #expect(n.pendingPoops == [N.poopDelay.upperBound])
        #expect(n.totalTokens == 0)
    }
}

/// 조르기 (PLAN.md 18)
struct BuddyNurtureNagTests {
    typealias N = BuddyNurture

    @Test func 배부르고_깨끗하면_조르지_않음() {
        #expect(N().nagEvent == nil)
    }

    @Test func 굶으면_똥보다_밥이_먼저() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 2)
        n.feed(random: 0); n.feed(random: 0)
        _ = n.pass(awake: 1000 * 3600)
        #expect(n.poops == 2)
        #expect(n.nagEvent == .starving)
    }

    @Test func 똥이_둘이면_치워_달라고() {
        var n = N()
        n.addKeys(N.tokensPerMeal * 2)
        n.feed(random: 0); n.feed(random: 0)
        _ = n.pass(awake: N.poopDelay.upperBound)
        #expect(n.hunger == .fine)
        #expect(n.nagEvent == .messy)
    }

    @Test func 굶을수록_자주_조름() {
        #expect(N.nagInterval(.starving) < N.nagInterval(.messy))
        #expect(N.nagInterval(.messy) < N.nagInterval(.peckish))
    }
}

/// 넓은 창의 밥그릇·똥 자리 (PLAN.md 18.4)
struct NurtureLayoutTests {
    typealias L = NurtureLayout

    @Test(arguments: [1.0, 0.75, 1.3])
    func 밥그릇_가운데는_밥그릇(u: CGFloat) {
        let c = L.bowlCenter
        #expect(L.hit(CGPoint(x: c.x * u, y: c.y * u), u: u, poops: 0) == .bowl)
    }

    @Test func 똥은_있는_것만_눌림() {
        // 맨 위(세 번째) 자리의 꼭대기 — 아래 두 똥과 겹치지 않는 곳
        let s = L.poopSpots[2]
        let p = CGPoint(x: s.x, y: s.y - 8)
        #expect(L.hit(p, u: 1, poops: 2) == nil)
        #expect(L.hit(p, u: 1, poops: 3) == .poop)
        #expect(L.hit(CGPoint(x: L.poopSpots[0].x, y: L.poopSpots[0].y - 3), u: 1, poops: 0) == nil)
    }

    @Test func 펫과_키보드_자리는_통과() {
        // 가운데 96pt(16…112)의 키보드·머리 자리는 펫이 받는다
        for p in [CGPoint(x: 64, y: 40), CGPoint(x: 64, y: 82), CGPoint(x: 30, y: 82), CGPoint(x: 100, y: 82)] {
            #expect(L.hit(p, u: 1, poops: 3) == nil, "\(p)")
        }
    }

    @Test func 자리는_모두_창_안() {
        let box = CGRect(origin: .zero, size: L.size)
        #expect(box.contains(L.bowlHit))
        #expect(box.contains(L.progressBar))
        for i in L.poopSpots.indices { #expect(box.contains(L.poopRect(i)), "\(i)") }
    }
}
