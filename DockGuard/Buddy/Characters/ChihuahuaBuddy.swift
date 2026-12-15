import SwiftUI

/// 다섯 번째 펫 (시안): 사나운 치와와. 작은 몸에 커다란 귀, 튀어나온 눈, 늘 찌푸린 눈썹, 송곳니가 보이는 으르렁 입.
nonisolated struct ChihuahuaBuddy: BuddyCharacter {
    let id = "chihuahua"
    var name: String { String(localized: "치와와") }
    let geometry = BuddyGeometry(pawX: 15, pawLift: 12)

    private static let fur = Color(red: 0.93, green: 0.74, blue: 0.50)
    private static let furDark = Color(red: 0.80, green: 0.56, blue: 0.33)
    private static let muzzle = Color(red: 0.99, green: 0.92, blue: 0.80)
    private static let earInner = Color(red: 0.98, green: 0.66, blue: 0.66)
    private var ink: Color { BuddyCanvas.ink }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH = (sleepy ? 31 : 37) * u
        let headW = 46 * u
        let headY = H - 26 * u - headH + (sleepy ? 6 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)
        let fierce = face != .surprised   // 놀랄 때만 눈썹이 풀린다

        // 커다란 귀: 머리 위 양옆으로 비스듬히 쭉 (놀라면 쫑긋 더 세움, 졸리면 옆으로 처짐)
        for side in [-1.0, 1.0] {
            let s = CGFloat(side)
            let baseIn = CGPoint(x: W / 2 + s * 6 * u, y: head.minY + 4 * u)
            let baseOut = CGPoint(x: W / 2 + s * 21 * u, y: head.minY + 13 * u)
            let tip: CGPoint = switch face {
            case .surprised: CGPoint(x: W / 2 + s * 24 * u, y: head.minY - 20 * u)
            case .sleepy: CGPoint(x: W / 2 + s * 36 * u, y: head.minY - 2 * u)
            default: CGPoint(x: W / 2 + s * 31 * u, y: head.minY - 14 * u)
            }
            // 오른쪽 귀는 끝이 바깥으로 툭 접힌다 (놀라면 둘 다 쫑긋 펴짐)
            let folded = side > 0 && face != .surprised
            func lerp(_ p: CGPoint, _ q: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t) }
            let foldIn = lerp(baseIn, tip, 0.55), foldOut = lerp(baseOut, tip, 0.55)
            let top = folded ? [foldIn, foldOut] : [tip]
            var ear = Path()
            ear.move(to: baseIn); top.forEach { ear.addLine(to: $0) }; ear.addLine(to: baseOut); ear.closeSubpath()
            ctx.fill(ear, with: .color(Self.fur))
            ctx.stroke(ear, with: .color(ink.opacity(0.7)), style: StrokeStyle(lineWidth: 1.1 * u, lineJoin: .round))
            let innerTop = folded ? lerp(lerp(foldIn, foldOut, 0.5), CGPoint(x: (baseIn.x + baseOut.x) / 2, y: (baseIn.y + baseOut.y) / 2), 0.15)
                                  : CGPoint(x: tip.x - s * 3 * u, y: tip.y + 4 * u)
            var inner = Path()
            inner.move(to: CGPoint(x: baseIn.x + s * 3.5 * u, y: baseIn.y + 2.5 * u))
            inner.addLine(to: innerTop)
            inner.addLine(to: CGPoint(x: baseOut.x - s * 3.5 * u, y: baseOut.y - 1 * u))
            inner.closeSubpath()
            ctx.fill(inner, with: .color(Self.earInner))
            if folded {
                // 접힌 끝: 귀 뒷면(조금 진한 털)이 바깥 아래로 늘어진다
                let flapTip = CGPoint(x: foldOut.x + s * 8 * u, y: foldOut.y + 5 * u)
                var flap = Path()
                flap.move(to: foldIn)
                flap.addQuadCurve(to: flapTip, control: CGPoint(x: foldIn.x + s * 7 * u, y: foldIn.y - 2 * u))
                flap.addLine(to: foldOut)
                flap.closeSubpath()
                ctx.fill(flap, with: .color(Self.furDark))
                ctx.stroke(flap, with: .color(ink.opacity(0.7)), style: StrokeStyle(lineWidth: 1.1 * u, lineJoin: .round))
            }
        }
        // 사과 머리 (이마가 둥글게 솟음)
        let headPath = Path(roundedRect: head, cornerRadius: headH * 0.48)
        ctx.fill(headPath, with: .linearGradient(Gradient(colors: [Self.fur, Self.furDark]),
                                                 startPoint: CGPoint(x: 0, y: head.minY), endPoint: CGPoint(x: 0, y: head.maxY)))
        ctx.stroke(headPath, with: .color(ink.opacity(0.7)), lineWidth: 1.1 * u)
        // 밝은 주둥이
        let muzzle = CGRect(x: W / 2 - 10 * u, y: head.minY + headH * 0.55, width: 20 * u, height: headH * 0.38)
        ctx.fill(Path(ellipseIn: muzzle), with: .color(Self.muzzle))

        // 튀어나온 큰 눈 + 찌푸린 눈썹
        let eyeY = head.minY + headH * (sleepy ? 0.48 : 0.42)
        for side in [-1.0, 1.0] {
            let s = CGFloat(side)
            let ex = W / 2 + s * 10 * u
            let r: CGFloat = face == .surprised ? 6 : 5
            switch face {
            case .sleepy, .blink:
                var a = Path()
                a.move(to: CGPoint(x: ex - 4 * u, y: eyeY)); a.addLine(to: CGPoint(x: ex + 4 * u, y: eyeY + 0.5 * u))
                ctx.stroke(a, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            case .hungry:
                // 반쯤 감은 짜증 눈
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 4.5 * u, y: eyeY - 1.5 * u, width: 9 * u, height: 5.5 * u)), with: .color(ink))
                ctx.fill(Path(CGRect(x: ex - 5 * u, y: eyeY - 3 * u, width: 10 * u, height: 3 * u)), with: .color(Self.fur))
                var lid = Path()
                lid.move(to: CGPoint(x: ex - 5 * u, y: eyeY)); lid.addLine(to: CGPoint(x: ex + 5 * u, y: eyeY))
                ctx.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
            default:
                let eye = CGRect(x: ex - r * u, y: eyeY - r * u, width: 2 * r * u, height: 2 * r * u)
                ctx.fill(Path(ellipseIn: eye), with: .color(ink))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - (r - 1.8) * u, y: eyeY - (r - 1.2) * u, width: 2.4 * u, height: 2.4 * u)), with: .color(.white))
                if face == .intense {
                    // 폭발: 눈 속 빨간 불꽃
                    ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.6 * u, y: eyeY - 0.5 * u, width: 3.2 * u, height: 3.2 * u)), with: .color(BuddyCanvas.hot))
                }
            }
            if fierce {
                // 바깥이 높고 안쪽이 내려온 V자 눈썹 (빠를수록 더 기울게)
                let tilt: CGFloat = face == .intense || face == .focused ? 4.5 : 3
                var brow = Path()
                brow.move(to: CGPoint(x: ex + s * 6 * u, y: eyeY - 8 * u))
                brow.addLine(to: CGPoint(x: ex - s * 4 * u, y: eyeY - 8 * u + tilt * u))
                ctx.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 2 * u, lineCap: .round))
            }
        }
        // 미간 주름
        if fierce && !sleepy {
            for dx in [-1.2, 1.2] {
                var w = Path()
                w.move(to: CGPoint(x: W / 2 + CGFloat(dx) * u, y: eyeY - 6 * u)); w.addLine(to: CGPoint(x: W / 2 + CGFloat(dx) * 0.6 * u, y: eyeY - 3 * u))
                ctx.stroke(w, with: .color(ink.opacity(0.5)), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round))
            }
        }
        // 코
        let noseY = muzzle.minY + 2.5 * u
        ctx.fill(Path(ellipseIn: CGRect(x: W / 2 - 2.6 * u, y: noseY - 1.6 * u, width: 5.2 * u, height: 3.4 * u)), with: .color(ink))
        // 입
        let mouthY = noseY + 4.5 * u
        switch face {
        case .normal, .blink, .focused, .intense:
            // 으르렁: 들린 윗입술 + 송곳니 두 개 (폭발이면 입을 크게)
            let wide: CGFloat = face == .intense ? 1.4 : 1
            if face == .intense {
                let open = CGRect(x: W / 2 - 5 * u, y: mouthY - 1 * u, width: 10 * u, height: 4.5 * u)
                ctx.fill(Path(roundedRect: open, cornerRadius: 2 * u), with: .color(Color(red: 0.55, green: 0.15, blue: 0.18)))
            }
            var lip = Path()
            lip.move(to: CGPoint(x: W / 2 - 5.5 * wide * u, y: mouthY + 1 * u))
            lip.addQuadCurve(to: CGPoint(x: W / 2, y: mouthY - 1 * u), control: CGPoint(x: W / 2 - 3 * u, y: mouthY - 2 * u))
            lip.addQuadCurve(to: CGPoint(x: W / 2 + 5.5 * wide * u, y: mouthY + 1 * u), control: CGPoint(x: W / 2 + 3 * u, y: mouthY - 2 * u))
            ctx.stroke(lip, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round, lineJoin: .round))
            for s in [-1.0, 1.0] {
                let fx = W / 2 + CGFloat(s) * 3 * u
                var fang = Path()
                fang.move(to: CGPoint(x: fx - 1.1 * u, y: mouthY - 0.6 * u))
                fang.addLine(to: CGPoint(x: fx, y: mouthY + 2.4 * u))
                fang.addLine(to: CGPoint(x: fx + 1.1 * u, y: mouthY - 0.6 * u))
                fang.closeSubpath()
                ctx.fill(fang, with: .color(.white))
                ctx.stroke(fang, with: .color(ink), style: StrokeStyle(lineWidth: 0.6 * u, lineJoin: .round))
            }
        case .surprised:
            ctx.stroke(Path(ellipseIn: CGRect(x: W / 2 - 2 * u, y: mouthY - 1 * u, width: 4 * u, height: 4 * u)), with: .color(ink), lineWidth: 1.3 * u)
        case .sleepy:
            // 자면서도 입꼬리는 뾰로통
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3 * u, y: mouthY + 0.5 * u))
            m.addQuadCurve(to: CGPoint(x: W / 2 + 3 * u, y: mouthY + 0.5 * u), control: CGPoint(x: W / 2, y: mouthY - 1.5 * u))
            ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
        case .hungry:
            CatBuddy.hungryMouth(&ctx, at: CGPoint(x: W / 2, y: mouthY), u: u, ink: ink)
        }
        // 화난 표시 (빠름·폭발): 머리 옆 십자 핏대
        if face == .focused || face == .intense {
            let p = CGPoint(x: head.maxX - 5 * u, y: head.minY + 6 * u)
            for a in [0.0, 90.0, 180.0, 270.0] {
                var v = Path()
                let rad = a * .pi / 180
                v.move(to: CGPoint(x: p.x + cos(rad) * 1.2 * u, y: p.y + sin(rad) * 1.2 * u))
                v.addQuadCurve(to: CGPoint(x: p.x + cos(rad) * 3.6 * u + sin(rad) * 1.2 * u, y: p.y + sin(rad) * 3.6 * u - cos(rad) * 1.2 * u),
                               control: CGPoint(x: p.x + cos(rad) * 3 * u, y: p.y + sin(rad) * 3 * u))
                ctx.stroke(v, with: .color(Color(red: 0.9, green: 0.15, blue: 0.15)), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
            }
        }
        if sleepy {
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.maxX + 2 * u, y: head.minY - 4 * u))
        }
    }

    func drawPaw(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let p = c.pawCenter(left: left, geometry: geometry), u = c.u
        // 작고 가는 앞발
        let rect = CGRect(x: p.x - 5.5 * u, y: p.y - 4.5 * u, width: 11 * u, height: 9 * u)
        ctx.fill(Path(ellipseIn: rect), with: .color(Self.fur))
        ctx.stroke(Path(ellipseIn: rect), with: .color(ink.opacity(0.7)), lineWidth: 1 * u)
        for dx in [-1.8, 1.8] {
            var toe = Path()
            toe.move(to: CGPoint(x: p.x + CGFloat(dx) * u, y: rect.minY + 0.5 * u)); toe.addLine(to: CGPoint(x: p.x + CGFloat(dx) * u, y: rect.minY + 2.3 * u))
            ctx.stroke(toe, with: .color(ink.opacity(0.7)), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
        }
    }

    func agentLine(_ signal: BuddySignal) -> String? {
        switch signal {
        case .working: nil
        case .done: String(localized: "끝났다! 왈!")
        case .attention: String(localized: "빨리 와 봐! 왈왈!")
        }
    }

    var keyPadCompletedLine: String { String(localized: "다 눌렀다, 흥!") }

    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "흥, 맛은 있네"), String(localized: "더 내놔! 왈!")]
        case .cleaned: [String(localized: "…고, 고맙다 왈")]
        case .noFood: [String(localized: "밥 어디 갔어!")]
        case .peckish: [String(localized: "으르릉… 배고파")]
        case .starving: [String(localized: "밥 내놔! 왈!"), String(localized: "배고파서 화나!")]
        case .messy: [String(localized: "당장 치워! 왈!")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "왈왈왈왈왈!!"), String(localized: "덤벼! 🔥"), String(localized: "키보드 물어뜯는다")]
        case .excited:
            [String(localized: "으르르릉!"), String(localized: "더 빨리 쳐!"), String(localized: "느려! 왈!")]
        case .sleepy:
            [String(localized: "깨우지 마… 으르릉"), String(localized: "자는 거 아냐…"), String(localized: "zzz… 왈…")]
        case .idle, .surprised:
            [String(localized: "왈!"), String(localized: "뭘 봐!"), String(localized: "만지면 문다!"),
             String(localized: "작다고 무시하지 마"), String(localized: "흥!")]
        }
    }
}
