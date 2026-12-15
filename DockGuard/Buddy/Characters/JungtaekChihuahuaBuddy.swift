import SwiftUI

/// 여섯 번째 펫: 사용자가 연필로 그린 "치와와(정택ver.)"를 그대로 살린 그림 (2026-12-15, PLAN.md 25).
/// 기니피그처럼 흰 바탕 + 연필 선만, 선은 일부러 흔들어 두 번 긋는다. 머리카락은 빼고(사용자 요청) 넓은 이마에 삐죽한 큰 귀,
/// 하이라이트 있는 눈, 미간 주름, 세모 코, 톱니 이빨이 다 보이는 으르렁 입, 버클 달린 목줄.
nonisolated struct JungtaekChihuahuaBuddy: BuddyCharacter {
    let id = "jungtaek"
    var name: String { String(localized: "치와와(정택ver.)") }
    let geometry = BuddyGeometry()

    private static let paper = Color(red: 0.99, green: 0.99, blue: 0.98)
    private static let pencil = Color(red: 0.13, green: 0.13, blue: 0.14)
    private var ink: Color { BuddyCanvas.ink }

    private typealias Jitter = BuddySketch.Jitter

    private func stroke(_ p: Path, _ ctx: inout GraphicsContext, _ w: CGFloat, _ opacity: Double = 1) {
        BuddySketch.stroke(p, &ctx, w, color: Self.pencil, opacity: opacity)
    }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH: CGFloat = (sleepy ? 35 : 42) * u
        let headW: CGFloat = 44 * u
        let top: CGFloat = H - 26 * u - headH + (sleepy ? 7 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: top, width: headW, height: headH)
        let cx = W / 2
        let k = headH / (42 * u)   // 졸릴 때 얼굴 위치를 함께 줄이는 비율
        func y(_ n: CGFloat) -> CGFloat { top + n * k * u }
        var j = Jitter(state: 11)

        // 귀: 머리 양옆으로 삐죽 나온 큰 뾰족 귀 (연필로 두 번 그은 선)
        for side in [-1.0, 1.0] as [CGFloat] {
            let lift: CGFloat = face == .surprised ? 6 : 0
            let tip: CGPoint = sleepy ? CGPoint(x: cx + side * 34 * u, y: y(4))
                : CGPoint(x: cx + side * (side < 0 ? 30 : 31) * u, y: top - (side < 0 ? 11 : 8) * u - lift * u)
            let a = CGPoint(x: cx + side * 14 * u, y: y(1))
            let b = CGPoint(x: cx + side * 23 * u, y: y(13))
            var ear = Path()
            ear.move(to: a); ear.addLine(to: tip); ear.addLine(to: b); ear.closeSubpath()
            ctx.fill(ear, with: .color(Self.paper))
            for pass in 0..<2 {
                var e = Path()
                let o = CGFloat(pass) * 0.8 * u
                e.move(to: CGPoint(x: a.x + j.next() * u, y: a.y + o))
                e.addLine(to: CGPoint(x: tip.x + j.next() * 1.2 * u, y: tip.y + o * 0.5))
                e.addLine(to: CGPoint(x: b.x + j.next() * u, y: b.y))
                stroke(e, &ctx, (pass == 0 ? 1.1 : 0.6) * u, pass == 0 ? 1 : 0.7)
            }
            var inner = Path()
            inner.move(to: CGPoint(x: a.x + side * 3 * u, y: a.y + 4 * u))
            inner.addLine(to: CGPoint(x: tip.x - side * 4 * u, y: tip.y + 6 * u))
            stroke(inner, &ctx, 0.6 * u, 0.6)
        }

        // 얼굴 바탕 + 연필로 몇 번 그은 머리 윤곽 (이마는 넓고 턱은 좁게)
        var skull = Path()
        skull.move(to: CGPoint(x: cx - 12 * u, y: y(38)))
        skull.addCurve(to: CGPoint(x: cx - 19 * u, y: y(6)), control1: CGPoint(x: cx - 21 * u, y: y(34)), control2: CGPoint(x: cx - 23 * u, y: y(14)))
        skull.addCurve(to: CGPoint(x: cx + 19 * u, y: y(5)), control1: CGPoint(x: cx - 12 * u, y: top - 3 * u), control2: CGPoint(x: cx + 12 * u, y: top - 4 * u))
        skull.addCurve(to: CGPoint(x: cx + 12 * u, y: y(38)), control1: CGPoint(x: cx + 23 * u, y: y(14)), control2: CGPoint(x: cx + 22 * u, y: y(33)))
        skull.addQuadCurve(to: CGPoint(x: cx - 12 * u, y: y(38)), control: CGPoint(x: cx, y: y(43)))
        ctx.fill(skull, with: .color(Self.paper))
        stroke(skull, &ctx, 1.1 * u)
        // 정수리에 짧게 그은 털 몇 가닥
        var tuft = Path()
        for i in 0..<5 {
            let x = cx + (CGFloat(i) - 2) * 3.5 * u + j.next() * u
            tuft.move(to: CGPoint(x: x, y: y(2) + abs(j.next()) * u))
            tuft.addLine(to: CGPoint(x: x + j.next() * 1.5 * u, y: top - (2 + abs(j.next()) * 2.5) * u))
        }
        stroke(tuft, &ctx, 0.6 * u, 0.7)

        // 눈 (하이라이트 있는 눈동자 + 안쪽이 내려간 화난 눈꺼풀)
        let eyeY = y(17)
        for side in [-1.0, 1.0] as [CGFloat] {
            let ex = cx + side * 8.5 * u
            switch face {
            case .blink, .sleepy:
                var a = Path()
                a.move(to: CGPoint(x: ex - 3.5 * u, y: eyeY))
                a.addQuadCurve(to: CGPoint(x: ex + 3.5 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 2.4 * u))
                stroke(a, &ctx, 1.2 * u)
            case .surprised:
                ctx.stroke(Path(ellipseIn: CGRect(x: ex - 4 * u, y: eyeY - 4 * u, width: 8 * u, height: 8 * u)), with: .color(Self.pencil), lineWidth: 1 * u)
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.6 * u, y: eyeY - 2.4 * u, width: 5.2 * u, height: 5.2 * u)), with: .color(Self.pencil))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.6 * u, y: eyeY - 1.6 * u, width: 1.8 * u, height: 1.8 * u)), with: .color(Self.paper))
            case .hungry:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.4 * u, y: eyeY - 0.5 * u, width: 4.8 * u, height: 3.4 * u)), with: .color(Self.pencil))
                var lid = Path()
                lid.move(to: CGPoint(x: ex - 4 * u, y: eyeY)); lid.addLine(to: CGPoint(x: ex + 4 * u, y: eyeY - 0.3 * u))
                stroke(lid, &ctx, 1.2 * u)
            case .normal, .focused, .intense:
                let squint: CGFloat = face == .intense ? 0.7 : 1
                var almond = Path()
                almond.move(to: CGPoint(x: ex - 4 * u, y: eyeY))
                almond.addQuadCurve(to: CGPoint(x: ex + 4 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY - 5.5 * squint * u))
                almond.addQuadCurve(to: CGPoint(x: ex - 4 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 4.5 * squint * u))
                stroke(almond, &ctx, 0.9 * u)
                let r: CGFloat = 2.3 * squint
                ctx.fill(Path(ellipseIn: CGRect(x: ex - r * u, y: eyeY - r * u, width: 2 * r * u, height: 2 * r * u)), with: .color(Self.pencil))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.3 * u, y: eyeY - 1.4 * u, width: 1.5 * u, height: 1.5 * u)), with: .color(Self.paper))
                let tilt: CGFloat = face == .normal ? 2 : 3.2
                var lid = Path()
                lid.move(to: CGPoint(x: ex + side * 4.5 * u, y: eyeY - 3.5 * u))
                lid.addLine(to: CGPoint(x: ex - side * 3.5 * u, y: eyeY - 3.5 * u + tilt * u))
                stroke(lid, &ctx, 1.3 * u)
            }
        }
        // 미간·콧등 주름 (으르렁)
        if face != .surprised && !sleepy {
            var w = Path()
            for side in [-1.0, 1.0] as [CGFloat] {
                w.move(to: CGPoint(x: cx + side * 1.2 * u, y: eyeY + 2.5 * u))
                w.addQuadCurve(to: CGPoint(x: cx + side * 3.5 * u, y: eyeY - 5 * u), control: CGPoint(x: cx + side * 0.5 * u, y: eyeY - 2 * u))
            }
            w.move(to: CGPoint(x: cx, y: y(8))); w.addLine(to: CGPoint(x: cx + 0.3 * u, y: eyeY - 3 * u))
            stroke(w, &ctx, 0.8 * u, 0.85)
        }

        // 세모 코
        let noseY = y(23.5)
        var nose = Path()
        nose.move(to: CGPoint(x: cx - 3.4 * u, y: noseY - 1.6 * u))
        nose.addLine(to: CGPoint(x: cx + 3.4 * u, y: noseY - 1.9 * u))
        nose.addLine(to: CGPoint(x: cx + 0.3 * u, y: noseY + 2.4 * u))
        nose.closeSubpath()
        ctx.fill(nose, with: .color(Self.pencil.opacity(0.75)))
        stroke(nose, &ctx, 0.9 * u)
        ctx.fill(Path(ellipseIn: CGRect(x: cx - 1.8 * u, y: noseY - 1.2 * u, width: 2 * u, height: 1.2 * u)), with: .color(Self.paper))

        // 입
        let mouthY = y(28.5)
        switch face {
        case .normal, .blink, .focused, .intense:
            snarl(&ctx, cx: cx, y: mouthY, s: face == .intense ? 1.25 : 1, u: u, j: &j)
        case .surprised:
            let o = CGRect(x: cx - 2.5 * u, y: mouthY - 1 * u, width: 5 * u, height: 5.5 * u)
            ctx.fill(Path(ellipseIn: o), with: .color(Self.pencil.opacity(0.6)))
            stroke(Path(ellipseIn: o), &ctx, 1 * u)
        case .sleepy:
            var m = Path()
            m.move(to: CGPoint(x: cx - 5 * u, y: mouthY))
            m.addQuadCurve(to: CGPoint(x: cx + 5 * u, y: mouthY - 0.5 * u), control: CGPoint(x: cx, y: mouthY + 1.5 * u))
            stroke(m, &ctx, 1 * u)
            var fang = Path()   // 자면서도 송곳니 하나
            fang.move(to: CGPoint(x: cx + 2 * u, y: mouthY + 0.3 * u))
            fang.addLine(to: CGPoint(x: cx + 2.8 * u, y: mouthY + 2.6 * u))
            fang.addLine(to: CGPoint(x: cx + 3.6 * u, y: mouthY + 0.1 * u))
            ctx.fill(fang, with: .color(Self.paper))
            stroke(fang, &ctx, 0.7 * u)
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: CGPoint(x: cx, y: mouthY + 0.5 * u), u: u, ink: Self.pencil, drool: Color.clear)
        }

        // 버클 달린 목줄
        if !sleepy {
            let ny = y(37.5)
            var collar = Path()
            collar.move(to: CGPoint(x: cx - 11 * u, y: ny - 1.5 * u))
            collar.addQuadCurve(to: CGPoint(x: cx + 11 * u, y: ny - 1.5 * u), control: CGPoint(x: cx, y: ny + 2 * u))
            collar.move(to: CGPoint(x: cx - 10.5 * u, y: ny + 1 * u))
            collar.addQuadCurve(to: CGPoint(x: cx + 10.5 * u, y: ny + 1 * u), control: CGPoint(x: cx, y: ny + 4.5 * u))
            stroke(collar, &ctx, 0.9 * u)
            let buckle = CGRect(x: cx + 4 * u, y: ny - 0.5 * u, width: 3 * u, height: 3.2 * u)
            ctx.fill(Path(buckle), with: .color(Self.paper))
            stroke(Path(buckle), &ctx, 0.8 * u)
        }

        // 화남 표시: 머리 옆 연필 빗금 (빠름 2줄, 폭발 3줄)
        if face == .focused || face == .intense {
            var marks = Path()
            let n = face == .intense ? 3 : 2
            for i in 0..<n {
                let a = -0.9 + CGFloat(i) * 0.45
                let o = CGPoint(x: head.maxX + 5 * u, y: y(14))
                marks.move(to: CGPoint(x: o.x + cos(a) * 2 * u, y: o.y + sin(a) * 2 * u))
                marks.addLine(to: CGPoint(x: o.x + cos(a) * 6 * u, y: o.y + sin(a) * 6 * u))
            }
            stroke(marks, &ctx, 1 * u)
        }
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.maxX + 6 * u, y: top - 2 * u))
        }
    }

    /// 크게 벌린 으르렁 입: 위아래 톱니 이빨이 다 보인다
    private func snarl(_ ctx: inout GraphicsContext, cx: CGFloat, y m: CGFloat, s: CGFloat, u: CGFloat, j: inout Jitter) {
        let hw = 8.5 * s * u, depth = 6.5 * s * u
        var mouth = Path()
        mouth.move(to: CGPoint(x: cx - hw, y: m - 0.5 * u))
        mouth.addQuadCurve(to: CGPoint(x: cx + hw, y: m - 1 * u), control: CGPoint(x: cx, y: m - 3 * s * u))
        mouth.addQuadCurve(to: CGPoint(x: cx - hw, y: m - 0.5 * u), control: CGPoint(x: cx, y: m + depth * 1.5))
        mouth.closeSubpath()
        ctx.fill(mouth, with: .color(Self.pencil.opacity(0.55)))
        var clipped = ctx
        clipped.clip(to: mouth)
        // 윗니: 아래로 뾰족한 톱니 (양 끝은 긴 송곳니)
        var upper = Path()
        let topY = m - 3 * s * u
        upper.move(to: CGPoint(x: cx - hw, y: topY))
        let n = 8
        for i in 0..<n {
            let x0 = cx - hw + CGFloat(i) / CGFloat(n) * 2 * hw
            let x1 = cx - hw + (CGFloat(i) + 1) / CGFloat(n) * 2 * hw
            let fang: CGFloat = (i == 1 || i == n - 2) ? 2.2 : 1
            upper.addLine(to: CGPoint(x: (x0 + x1) / 2 + j.next() * 0.3 * u, y: m + (1.2 * fang + abs(j.next()) * 0.5) * s * u))
            upper.addLine(to: CGPoint(x: x1, y: m + 0.2 * u))
        }
        upper.addLine(to: CGPoint(x: cx + hw, y: topY)); upper.closeSubpath()
        clipped.fill(upper, with: .color(Self.paper))
        stroke(upper, &clipped, 0.6 * u)
        // 아랫니: 위로 뾰족한 톱니
        var lower = Path()
        let botY = m + depth + 1 * u, baseY = m + depth * 0.62
        lower.move(to: CGPoint(x: cx - hw, y: botY))
        lower.addLine(to: CGPoint(x: cx - hw, y: baseY))
        let k = 7
        for i in 0..<k {
            let x0 = cx - hw + CGFloat(i) / CGFloat(k) * 2 * hw
            let x1 = cx - hw + (CGFloat(i) + 1) / CGFloat(k) * 2 * hw
            lower.addLine(to: CGPoint(x: (x0 + x1) / 2 + j.next() * 0.3 * u, y: baseY - (1.4 + abs(j.next()) * 0.5) * s * u))
            lower.addLine(to: CGPoint(x: x1, y: baseY + j.next() * 0.3 * u))
        }
        lower.addLine(to: CGPoint(x: cx + hw, y: botY)); lower.closeSubpath()
        clipped.fill(lower, with: .color(Self.paper))
        stroke(lower, &clipped, 0.6 * u)
        stroke(mouth, &ctx, 1.1 * u)
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry)
        let u = c.u
        // 연필 선 앞발: 위가 열린 발 + 삐죽한 발가락
        let rect = CGRect(x: p.x - 5.5 * u, y: p.y - 4.5 * u, width: 11 * u, height: 9 * u)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 3.5 * u), with: .color(Self.paper))
        var outline = Path()
        outline.move(to: CGPoint(x: rect.minX + 0.5 * u, y: rect.minY - 2 * u))
        outline.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 1 * u))
        outline.move(to: CGPoint(x: rect.maxX - 0.5 * u, y: rect.minY - 2 * u))
        outline.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 1 * u))
        var toes = Path()
        toes.move(to: CGPoint(x: rect.minX, y: rect.maxY - 1 * u))
        for (i, dx) in [-3.8, -1.3, 1.3, 3.8].enumerated() {
            toes.addLine(to: CGPoint(x: p.x + CGFloat(dx) * u, y: rect.maxY + (i % 2 == 0 ? 0.6 : 0.2) * u))
            toes.addLine(to: CGPoint(x: p.x + (CGFloat(dx) + 1.25) * u, y: rect.maxY - 1.2 * u))
        }
        toes.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 1 * u))
        stroke(outline, &ctx, 1 * u)
        stroke(toes, &ctx, 0.9 * u)
    }

    // 말투: 사나운 치와와. 짧고 거칠게
    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "…크릉, 맛있네"), String(localized: "더. 왈.")]
        case .cleaned: [String(localized: "고맙단 말은 안 해")]
        case .noFood: [String(localized: "밥그릇 비었다")]
        case .peckish: [String(localized: "배에서 으르렁")]
        case .starving: [String(localized: "밥!! 왈!!"), String(localized: "배고파서 다 문다")]
        case .messy: [String(localized: "치워라, 왈")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "캬아앙!!"), String(localized: "다 물어버린다"), String(localized: "이빨 갈린다 🔥")]
        case .excited:
            [String(localized: "크르르릉"), String(localized: "더 세게 쳐"), String(localized: "이빨 보이지?")]
        case .sleepy:
            [String(localized: "…으르…"), String(localized: "꿈에서도 으르렁…"), String(localized: "건들면 문다…zz")]
        case .idle, .surprised:
            [String(localized: "뭘 봐"), String(localized: "작아도 맹수다"), String(localized: "목줄 건들지 마"),
             String(localized: "으르렁"), String(localized: "이빨 자랑 중")]
        }
    }

    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "끝. 왈.")
        case .attention: String(localized: "야, 와 봐!")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 켰다. 크릉.") }
}
