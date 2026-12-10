import SwiftUI

/// 두 번째 펫: 머리에 유자를 얹고 느긋하게 타이핑하는 카피바라 (원작, 도형으로 그림).
/// 연한 황갈색 둥근 머리와 굵은 윤곽선, 넓게 떨어진 점 눈, 진한 타원 주둥이, 위쪽 양옆의 작은 귀.
nonisolated struct CapybaraBuddy: BuddyCharacter {
    let id = "capybara"
    var name: String { String(localized: "카피바라") }
    let geometry = BuddyGeometry()

    // 연한 황갈색 얼굴, 진한 갈색 주둥이 (2026-12-10 사용자가 보낸 참고 그림의 느낌).
    // 윤곽선 없이 고양이처럼 위→아래 그러데이션으로 입체감.
    private static let fur1 = Color(red: 0.89, green: 0.76, blue: 0.58)
    private static let fur2 = Color(red: 0.71, green: 0.54, blue: 0.36)
    private static let muzzle = Color(red: 0.62, green: 0.45, blue: 0.30)
    private static let muzzleDark = Color(red: 0.50, green: 0.34, blue: 0.22)
    private static let yuzu = Color(red: 1.0, green: 0.72, blue: 0.18)
    private static let leaf = Color(red: 0.35, green: 0.62, blue: 0.30)
    private static let line = Color(red: 0.20, green: 0.14, blue: 0.11)
    private var ink: Color { BuddyCanvas.ink }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH = (sleepy ? 32 : 42) * u
        let headW = 50 * u
        let headY = H - 26 * u - headH + (sleepy ? 8 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)

        // 귀: 위쪽 양옆의 작고 동그란 귀 (머리 뒤로 반쯤 숨음)
        for side in [-1.0, 1.0] {
            let ear = CGRect(x: W / 2 + side * 19 * u - 4.5 * u, y: head.minY - 1 * u, width: 9 * u, height: 8 * u)
            ctx.fill(Path(ellipseIn: ear), with: .linearGradient(Gradient(colors: [Self.fur1, Self.fur2]),
                                                                 startPoint: CGPoint(x: 0, y: ear.minY), endPoint: CGPoint(x: 0, y: ear.maxY)))
            ctx.fill(Path(ellipseIn: ear.insetBy(dx: 2.4 * u, dy: 2.2 * u).offsetBy(dx: 0, dy: 0.6 * u)), with: .color(Self.muzzle.opacity(0.75)))
        }
        // 머리: 둥근 네모, 위가 밝고 아래가 진한 그러데이션 (고양이와 같은 방식)
        let headPath = Path(roundedRect: head, cornerRadius: headH * 0.44, style: .continuous)
        ctx.fill(headPath, with: .linearGradient(Gradient(colors: [Self.fur1, Self.fur2]),
                                                 startPoint: CGPoint(x: 0, y: head.minY), endPoint: CGPoint(x: 0, y: head.maxY)))

        // 유자: 머리 위에 얹은 작은 귤
        let yz = CGRect(x: W / 2 + 1 * u, y: head.minY - 9 * u, width: 12 * u, height: 11 * u)
        ctx.fill(Path(ellipseIn: yz), with: .linearGradient(Gradient(colors: [Self.yuzu, Color(red: 0.96, green: 0.55, blue: 0.10)]),
                                                            startPoint: CGPoint(x: 0, y: yz.minY), endPoint: CGPoint(x: 0, y: yz.maxY)))
        ctx.fill(Path(ellipseIn: CGRect(x: yz.minX + 2.5 * u, y: yz.minY + 2 * u, width: 3 * u, height: 2.2 * u)), with: .color(.white.opacity(0.55)))
        var leaf = Path()
        let stem = CGPoint(x: yz.midX, y: yz.minY + 0.5 * u)
        leaf.move(to: stem)
        leaf.addQuadCurve(to: CGPoint(x: stem.x + 6 * u, y: stem.y - 3 * u), control: CGPoint(x: stem.x + 2 * u, y: stem.y - 4.5 * u))
        leaf.addQuadCurve(to: stem, control: CGPoint(x: stem.x + 4 * u, y: stem.y + 0.5 * u))
        ctx.fill(leaf, with: .color(Self.leaf))

        // 주둥이: 얼굴 가운데 아래의 진한 타원, 작은 콧구멍 둘
        let muzzleH = (sleepy ? 11 : 13.5) * u
        let muzzle = CGRect(x: W / 2 - 10.5 * u, y: head.maxY - muzzleH - (sleepy ? 4 : 7) * u, width: 21 * u, height: muzzleH)
        ctx.fill(Path(ellipseIn: muzzle), with: .linearGradient(Gradient(colors: [Self.muzzle, Self.muzzleDark]),
                                                               startPoint: CGPoint(x: 0, y: muzzle.minY), endPoint: CGPoint(x: 0, y: muzzle.maxY)))
        for side in [-1.0, 1.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: W / 2 + side * 3.6 * u - 0.9 * u, y: muzzle.minY + 3.4 * u, width: 1.8 * u, height: 1.5 * u)),
                     with: .color(Self.line))
        }

        // 눈: 주둥이 위, 넓게 떨어진 작은 점
        let eyeY = sleepy ? head.minY + 13 * u : muzzle.minY - 6 * u
        for side in [-1.0, 1.0] {
            let ex = W / 2 + side * 13 * u
            switch face {
            case .sleepy, .blink:
                var a = Path()
                a.move(to: CGPoint(x: ex - 2.8 * u, y: eyeY))
                a.addQuadCurve(to: CGPoint(x: ex + 2.8 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 2.6 * u))
                ctx.stroke(a, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.5 * u, lineCap: .round))
            case .normal:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.9 * u, y: eyeY - 1.9 * u, width: 3.8 * u, height: 3.8 * u)), with: .color(Self.line))
            case .focused:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.9 * u, y: eyeY - 1.9 * u, width: 3.8 * u, height: 3.8 * u)), with: .color(Self.line))
                var brow = Path()
                brow.move(to: CGPoint(x: ex - side * 4 * u, y: eyeY - 5.5 * u))
                brow.addLine(to: CGPoint(x: ex + side * 2.5 * u, y: eyeY - 3.8 * u))
                ctx.stroke(brow, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.5 * u, lineCap: .round))
            case .intense:
                var slit = Path()
                slit.move(to: CGPoint(x: ex - 3 * u, y: eyeY)); slit.addLine(to: CGPoint(x: ex + 3 * u, y: eyeY))
                ctx.stroke(slit, with: .color(Self.line), style: StrokeStyle(lineWidth: 2 * u, lineCap: .round))
                var brow = Path()
                brow.move(to: CGPoint(x: ex - side * 4 * u, y: eyeY - 5 * u))
                brow.addLine(to: CGPoint(x: ex + side * 2.5 * u, y: eyeY - 2.8 * u))
                ctx.stroke(brow, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.7 * u, lineCap: .round))
            case .surprised:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.8 * u, y: eyeY - 2.8 * u, width: 5.6 * u, height: 5.6 * u)), with: .color(Self.line))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.5 * u, y: eyeY - 1.8 * u, width: 1.6 * u, height: 1.6 * u)), with: .color(.white))
            case .hungry:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.9 * u, y: eyeY - 0.8 * u, width: 3.8 * u, height: 2.8 * u)), with: .color(Self.line))
                var brow = Path()
                brow.move(to: CGPoint(x: ex + side * 3.5 * u, y: eyeY - 3 * u))
                brow.addLine(to: CGPoint(x: ex - side * 2.5 * u, y: eyeY - 5.5 * u))
                ctx.stroke(brow, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
            }
        }
        // 볼: 폭발일 때만 빨갛게
        if face == .intense {
            for side in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: W / 2 + side * 18 * u - 3.5 * u, y: eyeY + 3 * u, width: 7 * u, height: 3.5 * u)),
                         with: .color(Color(red: 1, green: 0.45, blue: 0.4).opacity(0.6)))
            }
        }
        // 입: 주둥이 안, 콧구멍 아래 작은 ㅅ
        let mouthY = muzzle.minY + muzzle.height * 0.6
        switch face {
        case .surprised:
            ctx.fill(Path(ellipseIn: CGRect(x: W / 2 - 1.8 * u, y: mouthY - 1.2 * u, width: 3.6 * u, height: 3.6 * u)), with: .color(Self.line))
        case .intense:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3 * u, y: mouthY + 0.5 * u)); m.addLine(to: CGPoint(x: W / 2 + 3 * u, y: mouthY + 0.5 * u))
            ctx.stroke(m, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
        case .sleepy:
            break
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: CGPoint(x: W / 2, y: mouthY + 0.5 * u), u: u * 0.8, ink: Self.line)
        case .normal, .blink, .focused:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 1.8 * u, y: mouthY + 1.4 * u))
            m.addLine(to: CGPoint(x: W / 2, y: mouthY))
            m.addLine(to: CGPoint(x: W / 2 + 1.8 * u, y: mouthY + 1.4 * u))
            ctx.stroke(m, with: .color(Self.line), style: StrokeStyle(lineWidth: 1.1 * u, lineCap: .round, lineJoin: .round))
        }
        // 땀방울 (빠름·폭발)
        if face == .focused || face == .intense {
            var drop = Path()
            let d = CGPoint(x: head.minX + 5 * u, y: head.minY + 8 * u)
            drop.move(to: d)
            drop.addQuadCurve(to: CGPoint(x: d.x, y: d.y + 8 * u), control: CGPoint(x: d.x + 5 * u, y: d.y + 7 * u))
            drop.addQuadCurve(to: d, control: CGPoint(x: d.x - 5 * u, y: d.y + 7 * u))
            ctx.fill(drop, with: .color(Color(red: 0.55, green: 0.8, blue: 1.0)))
        }
        // 졸림 z z
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.maxX + 2 * u, y: head.minY - 2 * u))
        }
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry)
        let u = c.u
        let rect = CGRect(x: p.x - 6.5 * u, y: p.y - 4.5 * u, width: 13 * u, height: 9 * u)
        ctx.fill(Path(ellipseIn: rect), with: .color(Self.fur1))
        ctx.stroke(Path(ellipseIn: rect), with: .color(Self.fur2), lineWidth: 1 * u)   // 고양이처럼 털색 테두리
    }

    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "오물오물…"), String(localized: "유자도 있으면~")]
        case .cleaned: [String(localized: "개운하다~")]
        case .noFood: [String(localized: "천천히 기다릴게요")]
        case .peckish: [String(localized: "슬슬 출출하네요~")]
        case .starving: [String(localized: "너무 배고파요…"), String(localized: "풀 한 포기만…")]
        case .messy: [String(localized: "온천 가고 싶다…")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "느긋함은 잠시 접어 둠🔥"), String(localized: "온천물 데워지는 중"), String(localized: "이 속도 실화예요?")]
        case .excited:
            [String(localized: "또각또각~"), String(localized: "천천히 해도 돼요"), String(localized: "같이 쳐 볼까요")]
        case .sleepy:
            [String(localized: "온천 꿈 꾸는 중…"), String(localized: "음… 유자 향…"), String(localized: "zzz… 뭐라구요?")]
        case .idle, .surprised:
            [String(localized: "느긋하게 가요~"), String(localized: "유자 하나 드실래요?"), String(localized: "Dock은 내가 지킨다"),
             String(localized: "물 한 잔 마셨어요?"), String(localized: "어깨 한 번 펴요")]
        }
    }

    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "다 됐어요~")
        case .attention: String(localized: "확인 부탁해요~")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 켰다~ 🍊") }
}
