import SwiftUI

/// 세 번째 펫: 사용자가 연필로 그린 복슬복슬한 기니피그를 그대로 살린 그림 (2026-12-10, PLAN.md 17).
/// 흰 바탕 + 연필 선만. 그러데이션·홍조 없음, 귀엽게 다듬지 않는다 (사용자 요청 "저 이미지를 유지하는 게 중요").
/// 정수리 빗금 털, 양옆 휘갈긴 고리 털, 좌우가 다른 귀·눈, 비스듬한 콧구멍 둘, 인중 + 오므린 입술, 턱선, 가슴털.
nonisolated struct GuineaPigBuddy: BuddyCharacter {
    let id = "guineapig"
    var name: String { String(localized: "기니피그") }
    let geometry = BuddyGeometry()

    private static let paper = Color(red: 0.99, green: 0.99, blue: 0.98)
    private static let pencil = Color(red: 0.13, green: 0.13, blue: 0.14)
    private var ink: Color { BuddyCanvas.ink }

    /// 늘 같은 모양이 나오게 고정된 흔들림 (연필 선의 삐뚤빼뚤함)
    private struct Jitter {
        var state: UInt64
        mutating func next() -> Double {   // -1 ~ 1
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) % 10_000) / 5_000 - 1
        }
    }

    private func stroke(_ p: Path, _ ctx: inout GraphicsContext, _ w: CGFloat, _ opacity: Double = 1) {
        ctx.stroke(p, with: .color(Self.pencil.opacity(opacity)), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH = (sleepy ? 32 : 42) * u
        let headW = 52 * u
        let headY = H - 26 * u - headH + (sleepy ? 8 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)
        var j = Jitter(state: 7)

        // 바탕: 흰 종이색 몸 (윤곽선 없이, 털 선이 모양을 만든다)
        ctx.fill(Path(roundedRect: head.insetBy(dx: -3 * u, dy: 0), cornerRadius: headH * 0.42, style: .continuous), with: .color(Self.paper))

        // 귀: 손그림처럼 좌우가 다르다 — 오른쪽은 크고 굵은 C자, 왼쪽은 작게 꼬불꼬불
        do {
            let cx = W / 2 + 19 * u, cy = head.minY + 1 * u
            for k in 0..<2 {
                var ear = Path()
                let off = Double(k) * 0.7 * u
                ear.move(to: CGPoint(x: cx - 5 * u, y: cy + 0.5 * u + off))
                ear.addCurve(to: CGPoint(x: cx + 4 * u, y: cy + 5 * u),
                             control1: CGPoint(x: cx - 4 * u, y: cy - 7 * u - off),
                             control2: CGPoint(x: cx + 8 * u, y: cy - 4 * u))
                stroke(ear, &ctx, (k == 0 ? 1.7 : 1.0) * u)
            }
            var left = Path()
            let lx = W / 2 - 20 * u, ly = head.minY + 2 * u
            left.move(to: CGPoint(x: lx + 4 * u, y: ly))
            left.addCurve(to: CGPoint(x: lx - 1 * u, y: ly - 2 * u), control1: CGPoint(x: lx + 3 * u, y: ly - 5 * u), control2: CGPoint(x: lx + 1 * u, y: ly - 4 * u))
            left.addCurve(to: CGPoint(x: lx - 4 * u, y: ly + 3 * u), control1: CGPoint(x: lx - 3 * u, y: ly - 1 * u), control2: CGPoint(x: lx - 5 * u, y: ly + 1 * u))
            stroke(left, &ctx, 1.3 * u)
        }

        // 정수리·이마: 위에서 쏟아지듯 촘촘하고 제멋대로인 빗금 털
        var hatch = Path()
        for _ in 0..<34 {
            let t = (j.next() + 1) / 2
            let x = head.minX + 6 * u + t * (headW - 12 * u)
            let y = head.minY - 1 * u + abs(t - 0.5) * 6 * u + (j.next() + 1) * 3 * u
            let len = (3.5 + j.next() * 2.5) * u
            let lean = (t - 0.5) * 4 * u + j.next() * 1.5 * u
            hatch.move(to: CGPoint(x: x, y: y + len))
            hatch.addLine(to: CGPoint(x: x + lean, y: y - len * 0.5))
        }
        stroke(hatch, &ctx, 0.5 * u, 0.6)
        // 위로 길게 삐친 털 몇 가닥 (머리 밖까지)
        var spikes = Path()
        for _ in 0..<6 {
            let dx = j.next() * 14
            let base = CGPoint(x: head.midX + dx * u, y: head.minY + 3 * u)
            spikes.move(to: base)
            spikes.addQuadCurve(to: CGPoint(x: base.x + dx * 0.3 * u + j.next() * 1.5 * u, y: base.y - (7 + j.next() * 2.5) * u),
                                control: CGPoint(x: base.x + j.next() * 2 * u, y: base.y - 3 * u))
        }
        stroke(spikes, &ctx, 0.7 * u, 0.85)

        // 양옆: 연필로 휘갈긴 고리 모양 털 (두세 번 겹쳐서 엉킨 느낌)
        for side in [-1.0, 1.0] {
            for pass in 0..<2 {
                var scribble = Path()
                let x0 = head.midX + side * (headW / 2 - (3 + Double(pass)) * u)
                var y = head.minY + (4 + Double(pass) * 2) * u
                var p = CGPoint(x: x0, y: y)
                scribble.move(to: p)
                while y < head.maxY + 1 * u {
                    y += (5 + j.next() * 1.8) * u
                    let reach = (6.5 + j.next() * 3 - Double(pass) * 2) * u
                    let next = CGPoint(x: x0 + side * (j.next() * 1.2) * u, y: y)
                    // 바깥으로 둥글게 나갔다 돌아오는 고리
                    scribble.addCurve(to: next,
                                      control1: CGPoint(x: p.x + side * reach * 1.4, y: p.y - 4 * u),
                                      control2: CGPoint(x: next.x + side * reach * 0.9, y: next.y + 3 * u))
                    p = next
                }
                stroke(scribble, &ctx, (pass == 0 ? 0.75 : 0.55) * u, pass == 0 ? 0.85 : 0.55)
            }
        }

        // 눈: 넓게 떨어진 까만 타원 (빛 없음, 살짝 기울어짐)
        let eyeY0 = head.minY + (sleepy ? 13 : 14.5) * u
        let eyeY = eyeY0
        for side in [-1.0, 1.0] {
            // 손그림처럼 왼쪽 눈은 조금 높고 작게, 오른쪽은 조금 크고 낮게
            let ex = W / 2 + side * (side < 0 ? 12 : 13.5) * u
            let eyeY = eyeY0 + (side < 0 ? -0.8 : 0.6) * u
            let sz: CGFloat = side < 0 ? 0.9 : 1.08
            func oval(_ w: CGFloat, _ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
                    .applying(CGAffineTransform(rotationAngle: side * 0.15).concatenating(CGAffineTransform(translationX: ex, y: eyeY)))
            }
            switch face {
            case .sleepy, .blink:
                var a = Path()
                a.move(to: CGPoint(x: ex - 3 * u, y: eyeY))
                a.addQuadCurve(to: CGPoint(x: ex + 3 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 2.6 * u))
                stroke(a, &ctx, 1.4 * u)
            case .normal, .focused:
                ctx.fill(oval(5 * u * sz, 6.4 * u * sz), with: .color(Self.pencil))
                if face == .focused {
                    var brow = Path()
                    brow.move(to: CGPoint(x: ex - side * 4 * u, y: eyeY - 7 * u))
                    brow.addLine(to: CGPoint(x: ex + side * 2.5 * u, y: eyeY - 5.2 * u))
                    stroke(brow, &ctx, 1.2 * u)
                }
            case .intense:
                var slit = Path()
                slit.move(to: CGPoint(x: ex - 3 * u, y: eyeY)); slit.addLine(to: CGPoint(x: ex + 3 * u, y: eyeY))
                stroke(slit, &ctx, 1.8 * u)
                var brow = Path()
                brow.move(to: CGPoint(x: ex - side * 4 * u, y: eyeY - 5 * u))
                brow.addLine(to: CGPoint(x: ex + side * 2.5 * u, y: eyeY - 2.8 * u))
                stroke(brow, &ctx, 1.4 * u)
            case .surprised:
                ctx.fill(oval(6 * u * sz, 7.6 * u * sz), with: .color(Self.pencil))
            case .hungry:
                // 아래로 처진 반쪽 눈 + 안쪽이 올라간 눈썹 (연필로 한 번)
                ctx.fill(oval(5 * u * sz, 3.6 * u * sz).offsetBy(dx: 0, dy: 1 * u), with: .color(Self.pencil))
                var brow = Path()
                brow.move(to: CGPoint(x: ex + side * 4 * u, y: eyeY - 3.5 * u))
                brow.addLine(to: CGPoint(x: ex - side * 3 * u, y: eyeY - 6.5 * u))
                stroke(brow, &ctx, 1.1 * u)
            }
        }

        // 코: 바깥으로 비스듬한 작은 타원 콧구멍 둘
        let noseY = eyeY + 8 * u
        for side in [-1.0, 1.0] {
            let n = Path(ellipseIn: CGRect(x: -1.5 * u, y: -0.8 * u, width: 3 * u, height: 1.6 * u))
                .applying(CGAffineTransform(rotationAngle: side * 0.5).concatenating(CGAffineTransform(translationX: W / 2 + side * 3 * u, y: noseY)))
            ctx.fill(n, with: .color(Self.pencil))
        }

        // 입: 인중 선 + 오므린 입술(위 ㅅ, 아래 둥근 입술) + 턱 아래 긴 선
        let mouthY = noseY + 5 * u
        var philtrum = Path()
        philtrum.move(to: CGPoint(x: W / 2 - 0.3 * u, y: noseY + 1.5 * u))
        philtrum.addLine(to: CGPoint(x: W / 2, y: mouthY - 0.8 * u))
        stroke(philtrum, &ctx, 0.9 * u)
        switch face {
        case .surprised:
            ctx.stroke(Path(ellipseIn: CGRect(x: W / 2 - 1.8 * u, y: mouthY - 0.6 * u, width: 3.6 * u, height: 3.6 * u)),
                       with: .color(Self.pencil), lineWidth: 1 * u)
        case .intense:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3.5 * u, y: mouthY)); m.addLine(to: CGPoint(x: W / 2 + 3.5 * u, y: mouthY + 0.3 * u))
            stroke(m, &ctx, 1.2 * u)
        case .sleepy:
            break
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: CGPoint(x: W / 2, y: mouthY + 0.5 * u), u: u, ink: Self.pencil, drool: Color.clear)
        case .normal, .blink, .focused:
            var upper = Path()
            upper.move(to: CGPoint(x: W / 2 - 4 * u, y: mouthY + 0.6 * u))
            upper.addQuadCurve(to: CGPoint(x: W / 2, y: mouthY - 0.8 * u), control: CGPoint(x: W / 2 - 2 * u, y: mouthY - 1 * u))
            upper.addQuadCurve(to: CGPoint(x: W / 2 + 4 * u, y: mouthY + 0.6 * u), control: CGPoint(x: W / 2 + 2 * u, y: mouthY - 1 * u))
            stroke(upper, &ctx, 1 * u)
            var lower = Path()
            lower.move(to: CGPoint(x: W / 2 - 3.6 * u, y: mouthY + 0.8 * u))
            lower.addQuadCurve(to: CGPoint(x: W / 2 + 3.6 * u, y: mouthY + 0.8 * u), control: CGPoint(x: W / 2, y: mouthY + 3.4 * u))
            stroke(lower, &ctx, 0.9 * u)
        }
        if !sleepy {
            var chin = Path()
            chin.move(to: CGPoint(x: W / 2 - 13 * u, y: mouthY + 3.5 * u))
            chin.addQuadCurve(to: CGPoint(x: W / 2 + 12 * u, y: mouthY + 4.5 * u), control: CGPoint(x: W / 2, y: mouthY + 7 * u))
            stroke(chin, &ctx, 0.8 * u, 0.85)
        }
        // 가슴털: 턱선 아래, 두 앞발 사이로 살짝 삐친 짧은 털 (키보드 위까지)
        if !sleepy {
            var chest = Path()
            let top = mouthY + 6.5 * u, bottom = head.maxY + 0.5 * u
            for _ in 0..<14 {
                let x = W / 2 + j.next() * 8 * u
                let y = top + (j.next() + 1) / 2 * (bottom - top - 2.5 * u)
                let len = (2.2 + j.next() * 0.8) * u
                chest.move(to: CGPoint(x: x, y: y))
                chest.addLine(to: CGPoint(x: x + (x - W / 2) * 0.25 + j.next() * 0.6 * u, y: y + len))
            }
            stroke(chest, &ctx, 0.5 * u, 0.6)
        }

        // 땀방울: 연필 선으로 그린 물방울
        if face == .focused || face == .intense {
            var drop = Path()
            let d = CGPoint(x: head.minX + 3 * u, y: head.minY + 6 * u)
            drop.move(to: d)
            drop.addQuadCurve(to: CGPoint(x: d.x, y: d.y + 7 * u), control: CGPoint(x: d.x + 4.5 * u, y: d.y + 6 * u))
            drop.addQuadCurve(to: d, control: CGPoint(x: d.x - 4.5 * u, y: d.y + 6 * u))
            ctx.fill(drop, with: .color(Self.paper))
            stroke(drop, &ctx, 0.9 * u)
        }
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.maxX + 3 * u, y: head.minY - 2 * u))
        }
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry)
        let u = c.u
        // 연필 선 앞발: 위가 열린 둥근 발 + 발가락 갈퀴
        let rect = CGRect(x: p.x - 6 * u, y: p.y - 4.5 * u, width: 12 * u, height: 9 * u)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 4 * u), with: .color(Self.paper))
        var outline = Path()
        outline.move(to: CGPoint(x: rect.minX + 0.5 * u, y: rect.minY - 2 * u))
        outline.addQuadCurve(to: CGPoint(x: rect.minX + 2 * u, y: rect.maxY), control: CGPoint(x: rect.minX - 1 * u, y: rect.maxY - 2 * u))
        outline.move(to: CGPoint(x: rect.maxX - 0.5 * u, y: rect.minY - 2 * u))
        outline.addQuadCurve(to: CGPoint(x: rect.maxX - 2 * u, y: rect.maxY), control: CGPoint(x: rect.maxX + 1 * u, y: rect.maxY - 2 * u))
        stroke(outline, &ctx, 1 * u)
        var toes = Path()
        for dx in [-3.5, -1.2, 1.2, 3.5] {
            toes.move(to: CGPoint(x: p.x + dx * u, y: rect.maxY - 2.5 * u))
            toes.addLine(to: CGPoint(x: p.x + dx * 1.15 * u, y: rect.maxY + 0.3 * u))
        }
        stroke(toes, &ctx, 0.9 * u)
    }

    // 말투: 무뚝뚝하고 짧게 (귀여운 척 안 함)
    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "…냠."), String(localized: "건초는?")]
        case .cleaned: [String(localized: "됐다.")]
        case .noFood: [String(localized: "비었어.")]
        case .peckish: [String(localized: "출출.")]
        case .starving: [String(localized: "뀨… 배고파."), String(localized: "밥.")]
        case .messy: [String(localized: "치워.")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "털이 곤두섰다"), String(localized: "손이 안 보여"), String(localized: "…불 난다")]
        case .excited:
            [String(localized: "타닥타닥"), String(localized: "계속 쳐"), String(localized: "보고 있어")]
        case .sleepy:
            [String(localized: "…졸려"), String(localized: "건초 꿈 꾸는 중"), String(localized: "깨우지 마")]
        case .idle, .surprised:
            [String(localized: "뀨."), String(localized: "물 마셔"), String(localized: "Dock은 내가 본다"),
             String(localized: "허리 펴"), String(localized: "건초 있어?")]
        }
    }

    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "끝났어.")
        case .attention: String(localized: "이거 봐 줘.")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 켰네.") }
}
