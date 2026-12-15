import SwiftUI

/// 일곱 번째 펫: 사용자가 모눈 메모지에 파란 펜으로 그려 오려 낸 "치와와(JHver.)"를 살린 그림 (2026-12-15, PLAN.md 26).
/// 오려 낸 종이처럼 연한 모눈이 비치는 바탕 + 흔들린 파란 펜 선 (`BuddySketch`).
/// 위로 길쭉한 머리(목에서 잘록), 한쪽은 옆으로 접히고 한쪽은 쫑긋 선 둥근 귀, 이마 세 줄,
/// 짝짝이 큰 눈과 점 눈동자, 동그란 코, 윗니 한 줄과 송곳니 넷이 보이는 섬뜩한 웃음, ^ 모양 앞발.
nonisolated struct JHChihuahuaBuddy: BuddyCharacter {
    let id = "jh"
    var name: String { String(localized: "치와와(JHver.)") }
    let geometry = BuddyGeometry(pawX: 11, pawLift: 10)

    private static let paper = Color(red: 0.94, green: 0.94, blue: 0.91)
    private static let pen = Color(red: 0.16, green: 0.22, blue: 0.48)
    private static let grid = Color(red: 0.55, green: 0.66, blue: 0.85)
    private var ink: Color { BuddyCanvas.ink }

    private func stroke(_ p: Path, _ ctx: inout GraphicsContext, _ w: CGFloat, _ opacity: Double = 1) {
        BuddySketch.stroke(p, &ctx, w, color: Self.pen, opacity: opacity)
    }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH: CGFloat = (sleepy ? 40 : 48) * u
        let top: CGFloat = H - 26 * u - headH + (sleepy ? 6 * u : 0)
        let cx = W / 2
        let k = headH / (48 * u)
        func y(_ n: CGFloat) -> CGFloat { top + n * k * u }
        func pt(_ dx: CGFloat, _ n: CGFloat) -> CGPoint { CGPoint(x: cx + dx * u, y: y(n)) }

        // 귀: 왼쪽은 옆으로 접힌 둥근 세모, 오른쪽은 위로 쫑긋 선 둥근 귀 (놀라면 왼쪽도 들림, 졸리면 오른쪽도 처짐)
        var left = Path()
        let flop: CGFloat = face == .surprised ? -6 : 0
        left.move(to: pt(-13, 6))
        left.addQuadCurve(to: pt(-31, 3 + flop), control: pt(-22, -1 + flop))
        left.addQuadCurve(to: pt(-19, 15), control: pt(-30, 10))
        var right = Path()
        if sleepy {
            right.move(to: pt(13, 5))
            right.addQuadCurve(to: pt(30, 4), control: pt(22, -2))
            right.addQuadCurve(to: pt(19, 14), control: pt(29, 11))
        } else {
            right.move(to: pt(9, 3))
            right.addCurve(to: CGPoint(x: cx + 22 * u, y: top - 13 * u), control1: pt(15, -4), control2: CGPoint(x: cx + 14 * u, y: top - 13 * u))
            right.addCurve(to: pt(20, 13), control1: CGPoint(x: cx + 29 * u, y: top - 13 * u), control2: pt(27, 4))
        }
        for ear in [left, right] {
            var filled = ear; filled.closeSubpath()
            ctx.fill(filled, with: .color(Self.paper))
        }

        // 머리 윤곽: 위로 둥글고 길쭉, 입 아래에서 잘록했다가 다시 넓어진다
        var body = Path()
        body.move(to: pt(-18, 48))
        body.addQuadCurve(to: pt(-14, 41), control: pt(-14, 45))
        body.addCurve(to: pt(-19, 13), control1: pt(-15, 30), control2: pt(-20, 22))
        body.addCurve(to: pt(19, 12), control1: pt(-18, -4), control2: pt(18, -5))
        body.addCurve(to: pt(14, 40), control1: pt(20, 22), control2: pt(15, 30))
        body.addQuadCurve(to: pt(19, 48), control: pt(14, 44))
        var bodyFill = body; bodyFill.closeSubpath()
        ctx.fill(bodyFill, with: .color(Self.paper))
        // 비치는 모눈: 점선 가로줄 + 세로줄 하나
        var gridded = ctx
        gridded.clip(to: bodyFill)
        var rows = Path()
        for n in stride(from: CGFloat(4), to: 48, by: 7) {
            rows.move(to: CGPoint(x: cx - 30 * u, y: y(n))); rows.addLine(to: CGPoint(x: cx + 30 * u, y: y(n) + 0.6 * u))
        }
        gridded.stroke(rows, with: .color(Self.grid.opacity(0.5)), style: StrokeStyle(lineWidth: 0.35 * u, dash: [1.2 * u, 0.9 * u]))
        var col = Path()
        col.move(to: CGPoint(x: cx + 6 * u, y: top - 14 * u)); col.addLine(to: CGPoint(x: cx + 5.5 * u, y: y(48)))
        gridded.stroke(col, with: .color(Self.grid.opacity(0.45)), lineWidth: 0.35 * u)
        stroke(body, &ctx, 1 * u)
        stroke(left, &ctx, 1 * u)
        stroke(right, &ctx, 1 * u)

        // 이마 세 줄
        var lines = Path()
        lines.move(to: pt(-6, 5)); lines.addLine(to: pt(-6.3, 12))
        lines.move(to: pt(-2.5, 6)); lines.addLine(to: pt(-2, 13.5))
        lines.move(to: pt(1.5, 6)); lines.addLine(to: pt(2.5, 15))
        stroke(lines, &ctx, 0.7 * u)

        // 짝짝이 큰 눈 (왼쪽이 더 크고 기울었다)
        let big: CGFloat = face == .surprised ? 1.2 : 1
        let eyes: [(c: CGPoint, w: CGFloat, h: CGFloat, rot: CGFloat)] = [
            (pt(-9, 18), 10.5 * big, 12.5 * big, -0.25), (pt(9.5, 17), 8.5 * big, 11 * big, 0.12)
        ]
        for (i, e) in eyes.enumerated() {
            let oval = Path(ellipseIn: CGRect(x: -e.w / 2 * u, y: -e.h / 2 * u, width: e.w * u, height: e.h * u))
                .applying(CGAffineTransform(rotationAngle: e.rot).concatenating(CGAffineTransform(translationX: e.c.x, y: e.c.y)))
            switch face {
            case .blink, .sleepy:
                var a = Path()
                a.move(to: CGPoint(x: e.c.x - e.w / 2 * u, y: e.c.y))
                a.addQuadCurve(to: CGPoint(x: e.c.x + e.w / 2 * u, y: e.c.y), control: CGPoint(x: e.c.x, y: e.c.y + 3 * u))
                stroke(a, &ctx, 0.9 * u)
            case .hungry:
                ctx.fill(oval, with: .color(Self.paper))
                stroke(oval, &ctx, 0.9 * u)
                var lid = Path()
                lid.move(to: CGPoint(x: e.c.x - e.w / 2 * u, y: e.c.y - 0.5 * u)); lid.addLine(to: CGPoint(x: e.c.x + e.w / 2 * u, y: e.c.y))
                stroke(lid, &ctx, 0.9 * u)
                ctx.fill(Path(ellipseIn: CGRect(x: e.c.x - 0.8 * u, y: e.c.y + 1.5 * u, width: 1.6 * u, height: 1.6 * u)), with: .color(Self.pen))
            default:
                ctx.fill(oval, with: .color(Self.paper))
                stroke(oval, &ctx, 0.9 * u)
                // 눈동자: 왼쪽은 짧은 대시, 오른쪽은 작은 동그라미. 빠를수록 가운데로 몰린다
                let squeeze: CGFloat = face == .intense ? 1.8 : face == .focused ? 1 : 0
                let p = CGPoint(x: e.c.x + (i == 0 ? -1.5 + squeeze : 0.5 - squeeze) * u, y: e.c.y + (i == 0 ? 0 : 0.5) * u)
                if i == 0 && face != .surprised {
                    var dash = Path()
                    dash.move(to: CGPoint(x: p.x - 0.4 * u, y: p.y)); dash.addLine(to: CGPoint(x: p.x + 1.6 * u, y: p.y - 0.3 * u))
                    stroke(dash, &ctx, 0.9 * u)
                } else {
                    ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 0.9 * u, y: p.y - 1.1 * u, width: 1.8 * u, height: 2.2 * u)), with: .color(Self.pen), lineWidth: 0.7 * u)
                }
            }
        }
        // 왼쪽 눈 위 짧은 눈썹
        var brow = Path()
        brow.move(to: pt(-12.5, 10.5)); brow.addQuadCurve(to: pt(-7.5, 11), control: pt(-10, 9))
        stroke(brow, &ctx, 0.8 * u)

        // 주둥이 윤곽 + 동그란 코
        var muzzle = Path()
        muzzle.move(to: pt(-6, 24)); muzzle.addQuadCurve(to: pt(-10, 28), control: pt(-10, 25))
        muzzle.move(to: pt(4, 23.5)); muzzle.addQuadCurve(to: pt(10, 26), control: pt(8, 23.5))
        stroke(muzzle, &ctx, 0.8 * u)
        let nose = CGRect(x: cx - 1.8 * u, y: y(25), width: 4 * u, height: 3.2 * u)
        ctx.fill(Path(ellipseIn: nose), with: .color(Self.paper))
        stroke(Path(ellipseIn: nose), &ctx, 0.9 * u)

        // 입
        switch face {
        case .normal, .blink, .focused, .intense:
            grin(&ctx, cx: cx, y: y, u: u, wide: face == .intense ? 1.15 : 1)
        case .surprised:
            let o = CGRect(x: cx - 2.5 * u, y: y(31), width: 5 * u, height: 6 * u)
            stroke(Path(ellipseIn: o), &ctx, 0.9 * u)
        case .sleepy:
            var m = Path()
            m.move(to: pt(-10, 32)); m.addQuadCurve(to: pt(11, 30), control: pt(0, 37))
            stroke(m, &ctx, 0.9 * u)
            var fangs = Path()
            fangs.move(to: pt(-6, 33)); fangs.addLine(to: pt(-5.3, 36)); fangs.addLine(to: pt(-4.6, 33.4))
            fangs.move(to: pt(6, 32.5)); fangs.addLine(to: pt(6.7, 35.5)); fangs.addLine(to: pt(7.4, 32.4))
            stroke(fangs, &ctx, 0.7 * u)
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: pt(0, 33), u: u, ink: Self.pen, drool: Color.clear)
        }

        // 빠름·폭발: 머리 옆에 펜으로 그은 떨림 표시
        if face == .focused || face == .intense {
            var marks = Path()
            for i in 0..<(face == .intense ? 3 : 2) {
                let x = cx + (24 + CGFloat(i) * 2.2) * u
                marks.move(to: CGPoint(x: x, y: y(18) + CGFloat(i) * u)); marks.addLine(to: CGPoint(x: x + 0.5 * u, y: y(25) + CGFloat(i) * u))
            }
            stroke(marks, &ctx, 0.8 * u)
        }
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: cx + 26 * u, y: top - 2 * u))
        }
    }

    /// 섬뜩한 웃음: 크게 휜 입, 윗니 한 줄, 아래로 송곳니 둘, 위로 아랫니 둘, 아랫입술
    private func grin(_ ctx: inout GraphicsContext, cx: CGFloat, y: (CGFloat) -> CGFloat, u: CGFloat, wide s: CGFloat) {
        func pt(_ dx: CGFloat, _ n: CGFloat) -> CGPoint { CGPoint(x: cx + dx * s * u, y: y(n)) }
        var mouth = Path()
        mouth.move(to: pt(-13, 27.5))
        mouth.addCurve(to: pt(0, 40), control1: pt(-12, 34), control2: pt(-7, 40))
        mouth.addCurve(to: pt(13.5, 25), control1: pt(8, 40), control2: pt(12.5, 33))
        var fill = mouth
        fill.addQuadCurve(to: pt(-13, 27.5), control: pt(0, 29))
        ctx.fill(fill, with: .color(Self.paper))
        stroke(mouth, &ctx, 1 * u)
        // 윗니 줄
        var teeth = Path()
        teeth.move(to: pt(-8, 29.5)); teeth.addLine(to: pt(9, 28.6))
        teeth.move(to: pt(-7, 32.5)); teeth.addQuadCurve(to: pt(8, 31.6), control: pt(0, 33.4))
        for i in 0..<5 {
            let dx = -4.5 + CGFloat(i) * 2.6
            teeth.move(to: pt(dx, 29.4 - CGFloat(i) * 0.15)); teeth.addLine(to: pt(dx + 0.3, 32.6))
        }
        // 위 송곳니 (아래로), 아래 송곳니 (위로)
        teeth.move(to: pt(-8, 29.5)); teeth.addLine(to: pt(-7.3, 35)); teeth.addLine(to: pt(-6.3, 32.5))
        teeth.move(to: pt(9, 28.6)); teeth.addLine(to: pt(9, 34)); teeth.addLine(to: pt(8, 31.8))
        teeth.move(to: pt(-6, 37.5)); teeth.addLine(to: pt(-5.3, 35)); teeth.addLine(to: pt(-4.6, 37.3))
        teeth.move(to: pt(5, 37)); teeth.addLine(to: pt(5.7, 34.5)); teeth.addLine(to: pt(6.4, 36.8))
        stroke(teeth, &ctx, 0.65 * u)
        var lip = Path()
        lip.move(to: pt(-8, 37.5)); lip.addQuadCurve(to: pt(9, 36.5), control: pt(0, 39.5))
        stroke(lip, &ctx, 0.8 * u)
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry), u = c.u
        // 종이 조각 위에 펜으로 그은 ^ 앞발
        let chip = CGRect(x: p.x - 6 * u, y: p.y - 5 * u, width: 12 * u, height: 10 * u)
        ctx.fill(Path(roundedRect: chip, cornerRadius: 3 * u), with: .color(Self.paper))
        let tilt: CGFloat = left ? -0.6 : 0.6
        var v = Path()
        v.move(to: CGPoint(x: p.x - 4 * u, y: p.y + 2.5 * u))
        v.addLine(to: CGPoint(x: p.x + tilt * u, y: p.y - 3 * u))
        v.addLine(to: CGPoint(x: p.x + 4 * u, y: p.y + 2.8 * u))
        v.move(to: CGPoint(x: p.x + (left ? 1.5 : -1.5) * u, y: p.y + 2.8 * u))
        v.addLine(to: CGPoint(x: p.x + (left ? 3 : -3) * u, y: p.y + 1.2 * u))
        stroke(v, &ctx, 1 * u)
    }

    // 말투: 늘 히죽 웃는 치와와. 웃는 얼굴로 무서운 말
    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "냠, 히죽"), String(localized: "더 줘, 히히")]
        case .cleaned: [String(localized: "고마워… 히죽")]
        case .noFood: [String(localized: "밥그릇이 비었네, 히히")]
        case .peckish: [String(localized: "배고파서 웃음이 줄어")]
        case .starving: [String(localized: "웃을 힘도 없어"), String(localized: "밥… 히…")]
        case .messy: [String(localized: "치워 줘, 히죽")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "크하하하!!"), String(localized: "이빨 다 나온다 🔥"), String(localized: "멈추지 마, 히히")]
        case .excited:
            [String(localized: "히히히히"), String(localized: "더 쳐 봐"), String(localized: "웃음이 안 멈춰")]
        case .sleepy:
            [String(localized: "…눈 뜨고 자는 중"), String(localized: "히죽…zz"), String(localized: "꿈에서도 웃어")]
        case .idle, .surprised:
            [String(localized: "히죽"), String(localized: "웃는 거 맞아"), String(localized: "이빨 세어 볼래?"),
             String(localized: "눈 마주쳤다"), String(localized: "치와와 맞아")]
        }
    }

    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "다 됐다, 히죽")
        case .attention: String(localized: "이거 봐 봐, 히히")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 켰다, 히죽") }
}
