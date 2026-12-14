import SwiftUI

/// 네 번째 펫: 검은 단발머리에 분홍 고깔모자를 쓴 강아지 (2026-12-14 사용자가 보여 준 그림을 보고 도형으로 새로 그림).
/// 굵은 검은 테두리, 복슬복슬한 처진 귀, 앞머리가 일자로 잘린 단발, 웃을 때 혀를 쏙.
nonisolated struct PuppyBuddy: BuddyCharacter {
    let id = "puppy"
    var name: String { String(localized: "강아지") }
    let geometry = BuddyGeometry(pawX: 18)

    private static let fur = Color(red: 0.97, green: 0.81, blue: 0.62)
    private static let furShade = Color(red: 0.90, green: 0.68, blue: 0.48)
    private static let hair = Color(red: 0.07, green: 0.06, blue: 0.07)
    private static let hat = Color(red: 0.98, green: 0.66, blue: 0.82)
    private static let heart = Color(red: 0.96, green: 0.45, blue: 0.62)
    private static let tongue = Color(red: 0.95, green: 0.45, blue: 0.42)
    private var ink: Color { BuddyCanvas.ink }

    /// 원 여러 개를 하나의 테두리로: 굵게 칠한 뒤 안을 덮어 바깥선만 남긴다
    private func blob(_ circles: [CGRect], fill: Color, _ ctx: inout GraphicsContext, u: CGFloat) {
        for r in circles { ctx.stroke(Path(ellipseIn: r), with: .color(ink), lineWidth: 2.6 * u) }
        for r in circles { ctx.fill(Path(ellipseIn: r), with: .color(fill)) }
    }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH = (sleepy ? 33 : 41) * u
        let headW = 54 * u
        let headY = H - 26 * u - headH + (sleepy ? 7 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)
        let headPath = Path(roundedRect: head, cornerRadius: headH * 0.46)

        // 복슬복슬한 처진 귀 (머리 양옆 위, 머리 뒤에)
        for side in [-1.0, 1.0] {
            let ex = side < 0 ? head.minX + 1 * u : head.maxX - 1 * u, ey = head.minY + 11 * u
            let puffs: [(CGFloat, CGFloat, CGFloat)] = [(0, -3, 6), (side * 4, 1, 6.5), (side * 1, 6, 6), (side * -3, 2, 5.5)]
            var circles: [CGRect] = []
            for (dx, dy, r) in puffs {
                circles.append(CGRect(x: ex + (dx - r) * u, y: ey + (dy - r) * u, width: 2 * r * u, height: 2 * r * u))
            }
            blob(circles, fill: Self.fur, &ctx, u: u)
        }
        // 얼굴
        ctx.stroke(headPath, with: .color(ink), lineWidth: 2.6 * u)
        ctx.fill(headPath, with: .color(Self.fur))

        // 단발: 머리 윗부분을 덮고, 앞머리는 일자로 자른 뒤 가닥 사이를 살짝 파낸다
        let fringeY = head.minY + headH * 0.31
        ctx.drawLayer { layer in
            layer.clip(to: Path(roundedRect: head.insetBy(dx: -1.3 * u, dy: -1.3 * u), cornerRadius: headH * 0.48))
            var cap = Path()
            cap.move(to: CGPoint(x: head.minX - 2 * u, y: head.minY + headH * 0.62))
            cap.addLine(to: CGPoint(x: head.minX - 2 * u, y: head.minY - 2 * u))
            cap.addLine(to: CGPoint(x: head.maxX + 2 * u, y: head.minY - 2 * u))
            cap.addLine(to: CGPoint(x: head.maxX + 2 * u, y: head.minY + headH * 0.62))
            cap.addLine(to: CGPoint(x: W / 2 + 15 * u, y: fringeY))
            cap.addLine(to: CGPoint(x: W / 2 - 15 * u, y: fringeY))
            cap.closeSubpath()
            layer.fill(cap, with: .color(Self.hair))
            // 앞머리 가닥 사이 틈
            for k in -2...2 {
                let x = W / 2 + CGFloat(k) * 5.5 * u
                var gap = Path()
                gap.move(to: CGPoint(x: x - 0.9 * u, y: fringeY + 0.5 * u))
                gap.addLine(to: CGPoint(x: x, y: fringeY - 4 * u))
                gap.addLine(to: CGPoint(x: x + 0.9 * u, y: fringeY + 0.5 * u))
                layer.fill(gap, with: .color(Self.fur))
            }
        }
        // 옆머리: 볼 옆으로 길게 내려와 끝이 살짝 물결
        for side in [-1.0, 1.0] {
            let x0 = side < 0 ? head.minX - 1 * u : head.maxX + 1 * u
            let inner = x0 - side * 6.5 * u
            var lock = Path()
            lock.move(to: CGPoint(x: x0, y: head.minY + headH * 0.3))
            lock.addQuadCurve(to: CGPoint(x: x0 - side * 1 * u, y: head.maxY + 2 * u), control: CGPoint(x: x0 + side * 2 * u, y: head.maxY - headH * 0.25))
            lock.addQuadCurve(to: CGPoint(x: inner + side * 1.5 * u, y: head.maxY), control: CGPoint(x: x0 - side * 3.5 * u, y: head.maxY - 2 * u))
            lock.addQuadCurve(to: CGPoint(x: inner, y: head.minY + headH * 0.5), control: CGPoint(x: inner - side * 1.5 * u, y: head.maxY - headH * 0.2))
            lock.closeSubpath()
            ctx.fill(lock, with: .color(Self.hair))
        }
        // 분홍 머리핀 (왼쪽)
        for dx in [-2.2, 2.2] {
            let r = CGRect(x: W / 2 - 13 * u + CGFloat(dx) * u - 2 * u, y: head.minY + 1.5 * u, width: 4 * u, height: 3 * u)
            ctx.fill(Path(ellipseIn: r), with: .color(Self.heart))
            ctx.stroke(Path(ellipseIn: r), with: .color(ink), lineWidth: 0.8 * u)
        }
        // 고깔모자 (오른쪽으로 기울게) + 꼭대기 하트
        var cone = Path()
        let base0 = CGPoint(x: W / 2 - 1 * u, y: head.minY + 2 * u), base1 = CGPoint(x: W / 2 + 15 * u, y: head.minY - 1 * u)
        let tip = CGPoint(x: W / 2 + 12 * u, y: head.minY - 16 * u)
        cone.move(to: base0); cone.addLine(to: tip); cone.addLine(to: base1)
        cone.addQuadCurve(to: base0, control: CGPoint(x: W / 2 + 7 * u, y: head.minY + 3 * u))
        ctx.fill(cone, with: .color(Self.hat))
        ctx.stroke(cone, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineJoin: .round))
        drawHeart(at: CGPoint(x: tip.x, y: tip.y - 2.5 * u), size: 3.2 * u, &ctx, u: u)

        // 눈 (앞머리 아래)
        let eyeY = fringeY + headH * (sleepy ? 0.22 : 0.2)
        for side in [-1.0, 1.0] {
            let ex = W / 2 + side * 11 * u
            switch face {
            case .sleepy, .blink:
                var a = Path()
                a.move(to: CGPoint(x: ex - 3.5 * u, y: eyeY))
                a.addQuadCurve(to: CGPoint(x: ex + 3.5 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 3.5 * u))
                ctx.stroke(a, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            case .focused, .intense:
                // 앞머리에 눈썹이 가려서, 눈을 가로로 납작하게 해 힘준 표정
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 3 * u, y: eyeY - 1.8 * u, width: 6 * u, height: 3.6 * u)), with: .color(ink))
            case .surprised:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 3.3 * u, y: eyeY - 3.3 * u, width: 6.6 * u, height: 6.6 * u)), with: .color(ink))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.8 * u, y: eyeY - 2.4 * u, width: 2 * u, height: 2 * u)), with: .color(.white))
            case .normal:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.6 * u, y: eyeY - 2.6 * u, width: 5.2 * u, height: 5.2 * u)), with: .color(ink))
            case .hungry:
                ctx.fill(Path(roundedRect: CGRect(x: ex - 2.6 * u, y: eyeY - 0.6 * u, width: 5.2 * u, height: 3.4 * u), cornerRadius: 1.7 * u), with: .color(ink))
                var lid = Path()
                lid.move(to: CGPoint(x: ex - 3.4 * u, y: eyeY - 0.6 * u)); lid.addLine(to: CGPoint(x: ex + 3.4 * u, y: eyeY - 0.6 * u))
                ctx.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
            }
        }
        // 볼 (폭발할 때 진하게)
        if face == .intense || face == .surprised {
            for side in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: W / 2 + side * 17 * u - 3.5 * u, y: eyeY + 3 * u, width: 7 * u, height: 4 * u)),
                         with: .color(Color(red: 1, green: 0.55, blue: 0.55).opacity(0.6)))
            }
        }
        // 코와 입
        let noseY = eyeY + 2.5 * u
        if !sleepy {
            ctx.fill(Path(ellipseIn: CGRect(x: W / 2 - 2 * u, y: noseY - 1.4 * u, width: 4 * u, height: 2.8 * u)), with: .color(ink))
        }
        let mouthY = noseY + 3.5 * u
        switch face {
        case .normal, .blink, .intense:
            // 코에서 내려와 양옆으로 웃는 입 + 쏙 내민 혀 (폭발이면 더 길게)
            let long = face == .intense
            let tongue = CGRect(x: W / 2 - 2.6 * u, y: mouthY - 0.5 * u, width: 5.2 * u, height: (long ? 7.5 : 5.5) * u)
            ctx.fill(Path(roundedRect: tongue, cornerRadius: 2.6 * u), with: .color(Self.tongue))
            ctx.stroke(Path(roundedRect: tongue, cornerRadius: 2.6 * u), with: .color(ink), lineWidth: 1 * u)
            var groove = Path()
            groove.move(to: CGPoint(x: W / 2, y: mouthY + 1 * u)); groove.addLine(to: CGPoint(x: W / 2, y: tongue.maxY - 2 * u))
            ctx.stroke(groove, with: .color(ink.opacity(0.6)), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round))
            smile(at: CGPoint(x: W / 2, y: noseY), mouthY: mouthY, &ctx, u: u)
        case .focused:
            smile(at: CGPoint(x: W / 2, y: noseY), mouthY: mouthY, &ctx, u: u)
        case .surprised:
            ctx.stroke(Path(ellipseIn: CGRect(x: W / 2 - 2.2 * u, y: mouthY - 0.5 * u, width: 4.4 * u, height: 4.4 * u)), with: .color(ink), lineWidth: 1.4 * u)
        case .sleepy:
            break
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: CGPoint(x: W / 2, y: mouthY), u: u, ink: ink)
        }
        // 땀방울 (빠름·폭발)
        if face == .focused || face == .intense {
            var drop = Path()
            let d = CGPoint(x: head.maxX - 1 * u, y: head.minY + 5 * u)
            drop.move(to: d)
            drop.addQuadCurve(to: CGPoint(x: d.x, y: d.y + 8 * u), control: CGPoint(x: d.x + 5 * u, y: d.y + 7 * u))
            drop.addQuadCurve(to: d, control: CGPoint(x: d.x - 5 * u, y: d.y + 7 * u))
            ctx.fill(drop, with: .color(Color(red: 0.55, green: 0.8, blue: 1.0)))
        }
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.minX - 4 * u, y: head.minY - 2 * u))
        }
    }

    /// 코에서 내려와 양옆으로 올라가는 ω 입
    private func smile(at nose: CGPoint, mouthY: CGFloat, _ ctx: inout GraphicsContext, u: CGFloat) {
        var m = Path()
        m.move(to: CGPoint(x: nose.x, y: nose.y + 1 * u)); m.addLine(to: CGPoint(x: nose.x, y: mouthY))
        m.move(to: CGPoint(x: nose.x - 6 * u, y: mouthY - 1.5 * u))
        m.addQuadCurve(to: CGPoint(x: nose.x, y: mouthY), control: CGPoint(x: nose.x - 3 * u, y: mouthY + 1.8 * u))
        m.addQuadCurve(to: CGPoint(x: nose.x + 6 * u, y: mouthY - 1.5 * u), control: CGPoint(x: nose.x + 3 * u, y: mouthY + 1.8 * u))
        ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round, lineJoin: .round))
    }

    private func drawHeart(at p: CGPoint, size s: CGFloat, _ ctx: inout GraphicsContext, u: CGFloat) {
        var h = Path()
        h.move(to: CGPoint(x: p.x, y: p.y + s * 0.9))
        h.addCurve(to: CGPoint(x: p.x, y: p.y - s * 0.3), control1: CGPoint(x: p.x - s * 1.3, y: p.y), control2: CGPoint(x: p.x - s * 0.6, y: p.y - s * 1.1))
        h.addCurve(to: CGPoint(x: p.x, y: p.y + s * 0.9), control1: CGPoint(x: p.x + s * 0.6, y: p.y - s * 1.1), control2: CGPoint(x: p.x + s * 1.3, y: p.y))
        ctx.fill(h, with: .color(Self.heart))
        ctx.stroke(h, with: .color(ink), style: StrokeStyle(lineWidth: 1 * u, lineJoin: .round))
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry), u = c.u
        let rect = CGRect(x: p.x - 7.5 * u, y: p.y - 5.5 * u, width: 15 * u, height: 11 * u)
        ctx.fill(Path(ellipseIn: rect), with: .color(Self.fur))
        ctx.stroke(Path(ellipseIn: rect), with: .color(ink), lineWidth: 1.4 * u)
        // 발바닥 쪽 살짝 진한 자국 + 발가락 홈 두 줄
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3 * u, y: p.y - 0.5 * u, width: 6 * u, height: 3.5 * u)), with: .color(Self.furShade.opacity(0.7)))
        for dx in [-2.5, 2.5] {
            var toe = Path()
            toe.move(to: CGPoint(x: p.x + CGFloat(dx) * u, y: rect.minY + 0.5 * u)); toe.addLine(to: CGPoint(x: p.x + CGFloat(dx) * u, y: rect.minY + 2.5 * u))
            ctx.stroke(toe, with: .color(ink), style: StrokeStyle(lineWidth: 1 * u, lineCap: .round))
        }
    }

    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "냠냠! 멍!"), String(localized: "꼬리 흔드는 중")]
        case .cleaned: [String(localized: "멍멍! 고마워요"), String(localized: "깨끗하다멍")]
        case .noFood: [String(localized: "밥그릇이 텅…")]
        case .peckish: [String(localized: "간식 냄새?"), String(localized: "출출하다멍…")]
        case .starving: [String(localized: "끼잉… 배고파요"), String(localized: "밥 주세요멍…")]
        case .messy: [String(localized: "치워 주라멍…")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "왈왈왈왈!"), String(localized: "신난다멍🔥"), String(localized: "발바닥에 불나요")]
        case .excited:
            [String(localized: "다다닥!"), String(localized: "같이 치자멍"), String(localized: "헥헥, 좋아요")]
        case .sleepy:
            [String(localized: "쿨쿨… 멍…"), String(localized: "꿈에서 공 놀이"), String(localized: "음냐… 산책?")]
        case .idle, .surprised:
            [String(localized: "멍!"), String(localized: "오늘 파티예요?"), String(localized: "쓰다듬어 주세요"),
             String(localized: "산책 가요?"), String(localized: "앞머리 잘랐어요")]
        }
    }
}
