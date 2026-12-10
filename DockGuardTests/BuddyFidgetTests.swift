import Foundation
import Testing
@testable import DockGuard

/// ③ 키캡 뽁뽁이 · ⑦ AI 에이전트 알림 (PLAN.md 13)
@MainActor
struct BuddyFidgetTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    // MARK: 키 찾기

    @Test(arguments: [CGSize(width: 96, height: 96), CGSize(width: 72, height: 72), CGSize(width: 124.8, height: 124.8)])
    func 키_가운데를_누르면_그_키(size: CGSize) {
        let c = BuddyCanvas(size: size)
        for row in 0..<KeyPad.rows {
            for col in 0..<KeyPad.cols {
                let r = c.keyRect(row: row, col: col)
                let hit = c.key(at: CGPoint(x: r.midX, y: r.midY))
                #expect(hit?.row == row && hit?.col == col)
            }
        }
    }

    @Test func 키_사이_틈과_가장자리도_가까운_키로_키보드_밖은_nil() {
        let c = BuddyCanvas(size: CGSize(width: 96, height: 96))
        let kb = c.keyboardRect
        #expect(c.key(at: CGPoint(x: kb.minX + 0.5, y: kb.minY + 0.5))! == (0, 0))
        #expect(c.key(at: CGPoint(x: kb.maxX - 0.5, y: kb.maxY - 0.5))! == (KeyPad.rows - 1, KeyPad.cols - 1))
        // 첫 두 키 사이 틈
        let a = c.keyRect(row: 1, col: 0), b = c.keyRect(row: 1, col: 1)
        #expect(c.key(at: CGPoint(x: (a.maxX + b.minX) / 2, y: a.midY)) != nil)
        #expect(c.key(at: CGPoint(x: 48, y: kb.minY - 1)) == nil)   // 머리·앞발 쪽
        #expect(c.key(at: CGPoint(x: 2, y: kb.midY)) == nil)
    }

    // MARK: 뽁뽁이

    @Test func 키를_하나씩_켜고_같은_키는_세지_않음() {
        var pad = KeyPad()
        let r1 = pad.press(row: 0, col: 0, now: t0)
        #expect(r1 == .popped(count: 1))
        let r2 = pad.press(row: 0, col: 0, now: t0)
        #expect(r2 == .again)
        let r3 = pad.press(row: 1, col: 4, now: t0)
        #expect(r3 == .popped(count: 2))
        #expect(pad.popped == [0, KeyPad.keyCount - 1])
    }

    @Test func 다_켜면_축하하고_처음부터() {
        var pad = KeyPad()
        var results: [KeyPad.Press] = []
        for row in 0..<KeyPad.rows { for col in 0..<KeyPad.cols { results.append(pad.press(row: row, col: col, now: t0)) } }
        #expect(results.last == .completed)
        #expect(results.dropLast().allSatisfy { if case .popped = $0 { true } else { false } })
        #expect(pad.popped.isEmpty)
        let r4 = pad.press(row: 0, col: 0, now: t0)
        #expect(r4 == .popped(count: 1))
    }

    @Test func 한동안_안_누르면_저절로_꺼짐() {
        var pad = KeyPad()
        let r5 = pad.expireIfIdle(now: t0)
        #expect(!r5)   // 켜진 게 없으면 할 일 없음
        _ = pad.press(row: 1, col: 1, now: t0)
        let r6 = pad.expireIfIdle(now: t0 + KeyPad.resetAfter - 1)
        #expect(!r6)
        let r7 = pad.expireIfIdle(now: t0 + KeyPad.resetAfter)
        #expect(r7)
        #expect(pad.popped.isEmpty)
    }

    // MARK: 신호 주소

    @Test(arguments: BuddySignal.allCases)
    func 정해진_주소는_받음(signal: BuddySignal) {
        #expect(BuddySignal(url: signal.url) == signal)
        #expect(BuddySignal(url: URL(string: "DockGuard://Buddy/\(signal.rawValue.uppercased())/")!) == signal)
        #expect(BuddySignal(url: URL(string: "dockguard://buddy/\(signal.rawValue)?x=1")!) == signal)
    }

    @Test(arguments: ["dockguard://buddy/", "dockguard://buddy/say", "dockguard://buddy/done/extra",
                      "dockguard://other/done", "https://buddy/done", "dockguard:done", "dockguard://buddy/rm%20-rf"])
    func 그_밖의_주소는_무시(text: String) {
        #expect(BuddySignal(url: URL(string: text)!) == nil)
    }

    // MARK: 기다림

    @Test func 작업중_완료_확인필요() {
        var w = AgentWatch()
        let r8 = w.receive(.working, now: t0)
        #expect(r8)
        #expect(w.isWorking)
        let r9 = w.receive(.attention, now: t0 + 5)
        #expect(!r9)   // 확인을 받으면 이어서 일하므로 기다림 그대로
        #expect(w.isWorking)
        let r10 = w.receive(.done, now: t0 + 10)
        #expect(r10)
        #expect(!w.isWorking)
        let r11 = w.receive(.done, now: t0 + 11)
        #expect(!r11)
    }

    @Test func 끝_신호가_없으면_시간이_지나_그만_기다림() {
        var w = AgentWatch()
        w.receive(.working, now: t0)
        let r12 = w.expire(now: t0 + AgentWatch.workingTimeout - 1)
        #expect(!r12)
        let r13 = w.expire(now: t0 + AgentWatch.workingTimeout)
        #expect(r13)
        #expect(!w.isWorking)
    }

    @Test func 다됐어요_말풍선은_최소_시간_뒤_입력하면_닫힘() {
        var b = StickyBubble()
        let r14 = b.shouldDismiss(input: true, now: t0)
        #expect(!r14)   // 안 떠 있음
        b.show(now: t0)
        let r15 = b.shouldDismiss(input: false, now: t0 + 60)
        #expect(!r15)
        let r16 = b.shouldDismiss(input: true, now: t0 + StickyBubble.minimum - 0.5)
        #expect(!r16)
        let r17 = b.shouldDismiss(input: true, now: t0 + StickyBubble.minimum)
        #expect(r17)
        #expect(!b.isShown)
        b.show(now: t0)
        let r18 = b.shouldDismiss(input: false, now: t0 + StickyBubble.maximum)
        #expect(r18)
    }

    // MARK: 훅 설정

    @Test func 훅_설정은_올바른_JSON이고_세_신호를_조용히_보냄() throws {
        let text = AppState.agentHookSettings
        let json = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        let hooks = try #require(json["hooks"] as? [String: [[String: Any]]])
        #expect(Set(hooks.keys) == ["UserPromptSubmit", "Stop", "Notification"])
        #expect(hooks["Notification"]?.first?["matcher"] as? String == "permission_prompt")
        for (event, signal) in [("UserPromptSubmit", BuddySignal.working), ("Stop", .done), ("Notification", .attention)] {
            let handler = try #require((hooks[event]?.first?["hooks"] as? [[String: Any]])?.first)
            let command = try #require(handler["command"] as? String)
            #expect(command.hasPrefix("open -g \"\(signal.url.absoluteString)\""))
            #expect(command.contains(">/dev/null 2>&1 || true"))
            #expect(handler["async"] as? Bool == true)
        }
    }

    @Test func 펫마다_알림_말과_축하_말() {
        for c in BuddyCharacters.all {
            #expect(c.agentLine(.working) == nil)
            #expect(c.agentLine(.done)?.isEmpty == false)
            #expect(c.agentLine(.attention)?.isEmpty == false)
            #expect(!c.keyPadCompletedLine.isEmpty)
        }
    }
}
