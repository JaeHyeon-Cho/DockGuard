import Foundation
import Testing
@testable import DockGuard

/// Dock 친구 기분 (0.1초마다 update를 부르는 것을 흉내 냄)
struct BuddyBrainTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    /// `seconds` 동안 0.1초마다 키 `keysPerTick`개씩 입력
    private func run(_ brain: inout BuddyBrain, from t: Date, seconds: Double, keysPerTick: Int = 0, clicksPerTick: Int = 0) -> Date {
        // 0.1을 계속 더하면 부동소수점 오차가 쌓이므로, 시작 시각에서 곱해서 계산한다.
        let ticks = Int((seconds * 10).rounded())
        var now = t
        for i in stride(from: 1, through: ticks, by: 1) {
            now = t.addingTimeInterval(Double(i) / 10)
            brain.update(keys: keysPerTick, clicks: clicksPerTick, now: now)
        }
        return now
    }

    @Test func 처음은_평소() {
        let brain = BuddyBrain(now: start)
        #expect(brain.mood == .idle)
    }

    @Test func 키를_누르면_바로_신남() {
        var brain = BuddyBrain(now: start)
        let changed = brain.update(keys: 1, clicks: 0, now: start.addingTimeInterval(0.1))
        #expect(changed)
        #expect(brain.mood == .excited)
    }

    @Test func 타이핑을_멈추면_바로_평소로() {
        var brain = BuddyBrain(now: start)
        var t = run(&brain, from: start, seconds: 3, keysPerTick: 1)
        #expect(brain.mood == .excited)
        t = run(&brain, from: t, seconds: 0.3)
        #expect(brain.mood == .excited)                             // 키 사이 짧은 틈에는 그대로
        _ = run(&brain, from: t, seconds: 0.2)
        #expect(brain.mood == .idle)                                // 마지막 키 뒤 0.4초 넘으면 평소
    }

    @Test func 클릭만으로는_신나지_않음() {
        var brain = BuddyBrain(now: start)
        _ = run(&brain, from: start, seconds: 2, clicksPerTick: 1)
        #expect(brain.mood == .idle)
    }

    @Test func 오래_입력이_없으면_졸림_입력하면_깸() {
        var brain = BuddyBrain(now: start)
        var t = run(&brain, from: start, seconds: BuddyBrain.sleepAfter - 1)
        #expect(brain.mood == .idle)
        t = run(&brain, from: t, seconds: 1)
        #expect(brain.mood == .sleepy)
        _ = run(&brain, from: t, seconds: 0.5, clicksPerTick: 1)
        #expect(brain.mood == .idle)
    }

    @Test func 클릭하면_잠깐_놀람() {
        var brain = BuddyBrain(now: start)
        let changed = brain.poke(now: start)
        #expect(changed)
        #expect(brain.mood == .surprised)
        var t = run(&brain, from: start, seconds: 1)
        #expect(brain.mood == .surprised)
        t = run(&brain, from: t, seconds: 1)
        #expect(brain.mood == .idle)
    }

    @Test func 졸다가_클릭하면_놀랐다가_평소() {
        var brain = BuddyBrain(now: start)
        let t = run(&brain, from: start, seconds: BuddyBrain.sleepAfter + 1)
        #expect(brain.mood == .sleepy)
        brain.poke(now: t)
        #expect(brain.mood == .surprised)
        _ = run(&brain, from: t, seconds: 2)
        #expect(brain.mood == .idle)                                // 클릭이 입력으로 쳐서 깸
    }

    @Test func 기분이_그대로면_변화_없음으로_알림() {
        var brain = BuddyBrain(now: start)
        let changed = brain.update(keys: 0, clicks: 0, now: start.addingTimeInterval(0.1))
        #expect(!changed)
    }

    // MARK: - 타이핑 세기

    @Test func 타이핑_세기_보통_빠름_폭발() {
        // 0.1초마다 키 하나 = 초당 10타 → 3초 동안 꾸준히 치면 폭발 (기준 9타)
        var blazing = BuddyBrain(now: start)
        let t = run(&blazing, from: start, seconds: 3, keysPerTick: 1)
        #expect(blazing.mood == .excited)
        #expect(blazing.heat == .blazing)
        #expect(blazing.typingRate == 10)

        // 10번에 7번 키 = 초당 7타 → 빠름 (기준 5~9타)
        var fast = BuddyBrain(now: start)
        for i in 1...30 { fast.update(keys: i % 10 < 7 ? 1 : 0, clicks: 0, now: start.addingTimeInterval(Double(i) / 10)) }
        #expect(fast.heat == .fast)

        // 초당 4타 → 보통 (기준 5타 미만)
        var normal = BuddyBrain(now: start)
        for i in 1...30 { normal.update(keys: i % 5 < 2 ? 1 : 0, clicks: 0, now: start.addingTimeInterval(Double(i) / 10)) }
        #expect(normal.heat == .normal)
        _ = t
    }

    @Test func 잠깐_몰아쳐서는_폭발_안_함() {
        // 1초만 초당 10타로 치면 3초 평균은 3.3타 → 보통 (빠름 기준 5타 미만)
        var brain = BuddyBrain(now: start)
        _ = run(&brain, from: start, seconds: 1, keysPerTick: 1)
        #expect(brain.heat == .normal)
    }

    @Test func 빠르기_기준() {
        #expect(BuddyBrain.heat(forRate: 4.9) == .normal)
        #expect(BuddyBrain.heat(forRate: 5) == .fast)
        #expect(BuddyBrain.heat(forRate: 8.9) == .fast)
        #expect(BuddyBrain.heat(forRate: 9) == .blazing)
    }

    @Test func 멈추면_세기도_바로_보통() {
        var brain = BuddyBrain(now: start)
        let t = run(&brain, from: start, seconds: 3, keysPerTick: 1)
        #expect(brain.heat == .blazing)
        _ = run(&brain, from: t, seconds: 0.5)
        #expect(brain.mood == .idle)
        #expect(brain.heat == .normal)
    }

    @Test func 세기만_바뀌어도_변화로_알림() {
        var brain = BuddyBrain(now: start)
        var t = start
        var changes = 0
        for i in 1...30 {
            t = start.addingTimeInterval(Double(i) / 10)
            if brain.update(keys: 1, clicks: 0, now: t) { changes += 1 }
        }
        #expect(changes >= 2)   // 평소→신남(보통), 보통→빠름→폭발
    }

    // MARK: - 말풍선 한마디

    @Test func 기분마다_한마디가_있고_돌아가며_나옴() {
        for mood in BuddyMood.allCases {
            for heat in [BuddyHeat.normal, .fast, .blazing] {
                #expect(!BuddyLines.lines(mood: mood, heat: heat).isEmpty)
            }
        }
        let a = BuddyLines.line(mood: .idle, heat: .normal, index: 0)
        let b = BuddyLines.line(mood: .idle, heat: .normal, index: 1)
        #expect(a != b)                                                          // 연달아 같은 말 없음
        #expect(BuddyLines.line(mood: .idle, heat: .normal, index: -1) == BuddyLines.lines(mood: .idle, heat: .normal).last)
        #expect(BuddyLines.lines(mood: .excited, heat: .blazing) != BuddyLines.lines(mood: .excited, heat: .normal))
    }
}
