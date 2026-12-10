import SwiftUI

/// 첫 번째 펫: 미니 키보드를 앞발로 두드리는 고양이 (원작, 도형으로 그림).
nonisolated struct CatBuddy: BuddyCharacter {
    let id = "cat"
    var name: String { String(localized: "고양이") }
    let geometry = BuddyGeometry()

    private static let fur1 = Color(red: 0.99, green: 0.79, blue: 0.52)
    private static let fur2 = Color(red: 0.94, green: 0.60, blue: 0.33)
    private var ink: Color { BuddyCanvas.ink }

    func drawHead(_ face: BuddyFace, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let (W, H, u) = (c.W, c.H, c.u)
        let sleepy = face == .sleepy
        let headH = (sleepy ? 30 : 40) * u
        let headW = 52 * u
        let headY = H - 26 * u - headH + (sleepy ? 8 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)

        // 귀: 바깥쪽 밑동을 조금 더 낮게 (머리 둥근 모서리 안에 묻히게). 좌우를 똑같이 뒤집어 그린다.
        // 예전엔 오른쪽 귀만 바깥 밑동이 높아서 얼굴 밖으로 삐져나와 잘려 보였음 (2026-12-10 사용자 의견).
        for side in [-1.0, 1.0] {
            var ear = Path()
            let ex = W / 2 + side * 16 * u
            ear.move(to: CGPoint(x: ex + side * 8 * u, y: head.minY + 8 * u))   // 바깥
            ear.addLine(to: CGPoint(x: ex + side * 2 * u, y: head.minY - 8 * u))
            ear.addLine(to: CGPoint(x: ex - side * 8 * u, y: head.minY + 6 * u)) // 안쪽
            ear.closeSubpath()
            ctx.fill(ear, with: .color(Self.fur2))
        }
        ctx.fill(Path(roundedRect: head, cornerRadius: headH * 0.45),
                 with: .linearGradient(Gradient(colors: [Self.fur1, Self.fur2]),
                                       startPoint: CGPoint(x: 0, y: head.minY), endPoint: CGPoint(x: 0, y: head.maxY)))

        // 눈
        let eyeY = head.minY + headH * (sleepy ? 0.5 : 0.42)
        for side in [-1.0, 1.0] {
            let ex = W / 2 + side * 10 * u
            switch face {
            case .sleepy, .blink:
                var a = Path()
                a.move(to: CGPoint(x: ex - 4 * u, y: eyeY))
                a.addQuadCurve(to: CGPoint(x: ex + 4 * u, y: eyeY), control: CGPoint(x: ex, y: eyeY + 4 * u))
                ctx.stroke(a, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round))
            case .focused, .intense:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.6 * u, y: eyeY - 2.6 * u, width: 5.2 * u, height: 5.2 * u)), with: .color(ink))
                var brow = Path()
                brow.move(to: CGPoint(x: ex - side * 5 * u, y: eyeY - 7 * u))
                brow.addLine(to: CGPoint(x: ex + side * 3 * u, y: eyeY - 4.5 * u))
                ctx.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round))
            case .surprised:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 3.4 * u, y: eyeY - 3.4 * u, width: 6.8 * u, height: 6.8 * u)), with: .color(ink))
            case .normal:
                ctx.fill(Path(roundedRect: CGRect(x: ex - 2.2 * u, y: eyeY - 3.5 * u, width: 4.4 * u, height: 7 * u), cornerRadius: 2.2 * u), with: .color(ink))
            case .hungry:
                // 반쯤 감긴 눈 + 안쪽이 올라간 처진 눈썹
                ctx.fill(Path(roundedRect: CGRect(x: ex - 2.2 * u, y: eyeY - 1 * u, width: 4.4 * u, height: 4.5 * u), cornerRadius: 2.2 * u), with: .color(ink))
                var brow = Path()
                brow.move(to: CGPoint(x: ex + side * 4.5 * u, y: eyeY - 3.5 * u))
                brow.addLine(to: CGPoint(x: ex - side * 3 * u, y: eyeY - 6.5 * u))
                ctx.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            }
        }
        // 볼
        for side in [-1.0, 1.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: W / 2 + side * 17 * u - 4 * u, y: eyeY + 4 * u, width: 8 * u, height: 4.5 * u)),
                     with: .color(Color(red: 1, green: 0.5, blue: 0.5).opacity(face == .intense ? 0.85 : 0.5)))
        }
        // 입
        let mouthY = eyeY + 6.5 * u
        switch face {
        case .intense:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3.5 * u, y: mouthY)); m.addLine(to: CGPoint(x: W / 2 + 3.5 * u, y: mouthY))
            ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            ctx.fill(Path(roundedRect: CGRect(x: W / 2 + 0.5 * u, y: mouthY, width: 3.6 * u, height: 4 * u), cornerRadius: 1.8 * u),
                     with: .color(Color(red: 0.95, green: 0.35, blue: 0.4)))
        case .surprised:
            ctx.stroke(Path(ellipseIn: CGRect(x: W / 2 - 2.2 * u, y: mouthY - 1 * u, width: 4.4 * u, height: 4.4 * u)),
                       with: .color(ink), lineWidth: 1.4 * u)
        case .sleepy:
            break
        case .hungry:
            Self.hungryMouth(&ctx, at: CGPoint(x: W / 2, y: mouthY + 1 * u), u: u, ink: ink)
        case .normal, .blink, .focused:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3 * u, y: mouthY))
            m.addQuadCurve(to: CGPoint(x: W / 2, y: mouthY), control: CGPoint(x: W / 2 - 1.5 * u, y: mouthY + 2.5 * u))
            m.addQuadCurve(to: CGPoint(x: W / 2 + 3 * u, y: mouthY), control: CGPoint(x: W / 2 + 1.5 * u, y: mouthY + 2.5 * u))
            ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
        }
        // 땀방울 (빠름·폭발)
        if face == .focused || face == .intense {
            var drop = Path()
            let d = CGPoint(x: head.maxX - 4 * u, y: head.minY + 6 * u)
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
        let rect = CGRect(x: p.x - 7 * c.u, y: p.y - 5 * c.u, width: 14 * c.u, height: 10 * c.u)
        ctx.fill(Path(ellipseIn: rect), with: .color(Self.fur1))
        ctx.stroke(Path(ellipseIn: rect), with: .color(Self.fur2), lineWidth: 1 * c.u)
    }

    /// 배고픈 입: 벌어진 물결 입 + 한쪽으로 흐르는 침. 모든 펫이 함께 쓴다.
    /// `drool`이 투명이면 침을 선으로만 그린다 (연필 그림체).
    static func hungryMouth(_ ctx: inout GraphicsContext, at p: CGPoint, u: CGFloat, ink: Color,
                            drool: Color = Color(red: 0.6, green: 0.85, blue: 1.0)) {
        var m = Path()
        m.move(to: CGPoint(x: p.x - 4 * u, y: p.y + 1 * u))
        m.addQuadCurve(to: CGPoint(x: p.x - 1.3 * u, y: p.y + 0.6 * u), control: CGPoint(x: p.x - 2.7 * u, y: p.y - 0.6 * u))
        m.addQuadCurve(to: CGPoint(x: p.x + 1.3 * u, y: p.y + 0.6 * u), control: CGPoint(x: p.x, y: p.y + 2 * u))
        m.addQuadCurve(to: CGPoint(x: p.x + 4 * u, y: p.y + 1 * u), control: CGPoint(x: p.x + 2.7 * u, y: p.y - 0.6 * u))
        ctx.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.3 * u, lineCap: .round, lineJoin: .round))
        // 침 한 방울
        var d = Path()
        let s = CGPoint(x: p.x + 3 * u, y: p.y + 1.6 * u)
        d.move(to: s)
        d.addQuadCurve(to: CGPoint(x: s.x, y: s.y + 4.5 * u), control: CGPoint(x: s.x + 2.4 * u, y: s.y + 3.8 * u))
        d.addQuadCurve(to: s, control: CGPoint(x: s.x - 2.4 * u, y: s.y + 3.8 * u))
        if drool == .clear {
            ctx.stroke(d, with: .color(ink), lineWidth: 0.9 * u)
        } else {
            ctx.fill(d, with: .color(drool))
        }
    }

    func nurtureLines(_ event: BuddyNurtureEvent) -> [String] {
        switch event {
        case .fed: [String(localized: "냠냠! 맛있다냥"), String(localized: "츄르는 없어요?")]
        case .cleaned: [String(localized: "고마워요!"), String(localized: "깨끗하다냥")]
        case .noFood: [String(localized: "밥이 없다냥…")]
        case .peckish: [String(localized: "출출하다냥…"), String(localized: "간식 시간?")]
        case .starving: [String(localized: "배고파요… 냐…"), String(localized: "밥 주세요…"), String(localized: "힘이 안 나요…")]
        case .messy: [String(localized: "치워 주라냥…")]
        }
    }

    func lines(mood: BuddyMood, heat: BuddyHeat) -> [String] {
        switch mood {
        case .excited where heat == .blazing:
            [String(localized: "불타오른다🔥"), String(localized: "멈출 수 없어!"), String(localized: "손가락에 불났어요")]
        case .excited:
            [String(localized: "타닥타닥!"), String(localized: "같이 치는 중"), String(localized: "좋은 리듬이에요")]
        case .sleepy:
            [String(localized: "음냐… 5분만…"), String(localized: "꿈에서 타이핑 중"), String(localized: "zzz… 응?")]
        case .idle, .surprised:
            [String(localized: "냐옹?"), String(localized: "오늘도 화이팅!"), String(localized: "Dock은 내가 지킨다"),
             String(localized: "잠깐 쉬어도 돼요"), String(localized: "손가락 괜찮아요?")]
        }
    }
}
