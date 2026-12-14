import SwiftUI

/// 밥상: 나무 소반 위에 밥·김치·국·계란말이. 두드리면 그쪽 그릇이 들썩, 폭발하면 그릇이 번갈아 뛰고 밥알이 튄다.
///
/// 들썩임은 번쩍임 레이어(`drawHit`·`drawHot`) 하나로 보여 준다: 제자리 그릇을 상판 색으로 덮고
/// 그 위에 조금 띄운 그릇을 다시 그린다. 그래서 상판은 무늬 없는 한 가지 색이어야 한다.
nonisolated struct TableProp: BuddyProp {
    let id = "table"
    var name: String { String(localized: "밥상") }

    static let top = Color(red: 0.72, green: 0.47, blue: 0.27)
    static let edge = Color(red: 0.55, green: 0.33, blue: 0.18)
    static let leg = Color(red: 0.45, green: 0.27, blue: 0.15)
    static let porcelain = Color(red: 0.98, green: 0.97, blue: 0.94)
    static let blueRim = Color(red: 0.36, green: 0.52, blue: 0.78)
    static let rice = Color.white
    static let kimchi = Color(red: 0.88, green: 0.30, blue: 0.20)
    static let soup = Color(red: 0.93, green: 0.55, blue: 0.25)
    static let soupBowl = Color(red: 0.30, green: 0.22, blue: 0.18)
    static let egg = Color(red: 1.0, green: 0.84, blue: 0.35)

    enum Dish: Int, CaseIterable { case rice, kimchi, soup, egg }

    /// 상판 (위에서 조금 비스듬히 본 모습)
    private func topRect(_ c: BuddyCanvas) -> CGRect {
        CGRect(x: c.keyboardRect.minX + 1 * c.u, y: c.keyboardRect.minY - 2 * c.u, width: c.keyboardRect.width - 2 * c.u, height: 14 * c.u)
    }

    /// 그릇 자리 (제자리, 왼쪽부터 밥·김치·국·계란말이)
    func dishRect(_ d: Dish, _ c: BuddyCanvas) -> CGRect {
        let cx: [CGFloat] = [21, 39, 57, 75]
        return CGRect(x: (cx[d.rawValue] - 8) * c.u, y: topRect(c).minY + 1.5 * c.u, width: 16 * c.u, height: 10.5 * c.u)
    }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u, t = topRect(c), kb = c.keyboardRect
        // 다리 (앞 두 개만 보임, 개다리소반처럼 살짝 휜)
        for x in [t.minX + 7 * u, t.maxX - 7 * u] {
            var leg = Path()
            let out: CGFloat = x < c.W / 2 ? -1 : 1
            leg.move(to: CGPoint(x: x - 2 * u, y: t.maxY))
            leg.addQuadCurve(to: CGPoint(x: x + out * 1.5 * u, y: kb.maxY), control: CGPoint(x: x - out * 2 * u, y: t.maxY + 4 * u))
            leg.addLine(to: CGPoint(x: x + out * 1.5 * u + 3 * u, y: kb.maxY))
            leg.addQuadCurve(to: CGPoint(x: x + 2 * u, y: t.maxY), control: CGPoint(x: x + out * 0 * u, y: t.maxY + 4 * u))
            leg.closeSubpath()
            ctx.fill(leg, with: .color(Self.leg))
        }
        // 앞 가장자리 띠와 상판
        ctx.fill(Path(roundedRect: CGRect(x: t.minX, y: t.maxY - 3 * u, width: t.width, height: 5 * u), cornerRadius: 2 * u), with: .color(Self.edge))
        ctx.fill(Path(roundedRect: t, cornerRadius: 4 * u), with: .color(Self.top))
        ctx.stroke(Path(roundedRect: t, cornerRadius: 4 * u), with: .color(BuddyCanvas.ink.opacity(0.35)), lineWidth: 0.6 * u)
        for d in Dish.allCases { drawDish(d, lift: 0, &ctx, c) }
    }

    /// 그릇 하나 (`lift`만큼 위로 띄워서)
    private func drawDish(_ d: Dish, lift: CGFloat, glow: Bool = false, _ ctx: inout GraphicsContext, _ c: BuddyCanvas) {
        let u = c.u
        let r = dishRect(d, c).offsetBy(dx: 0, dy: -lift)
        let ink = BuddyCanvas.ink
        if glow {
            ctx.fill(Path(ellipseIn: r.insetBy(dx: -2 * u, dy: -1.5 * u)), with: .color(BuddyCanvas.lit.opacity(0.75)))
        }
        // 그릇 그림자 (띄웠을 때는 제자리에 작게)
        let shadowBase = dishRect(d, c)
        ctx.fill(Path(ellipseIn: CGRect(x: shadowBase.minX + 2 * u, y: shadowBase.maxY - 2 * u, width: shadowBase.width - 4 * u, height: 2.4 * u)),
                 with: .color(Color.black.opacity(lift > 0 ? 0.1 : 0.18)))
        switch d {
        case .rice:
            // 흰 사발 + 파란 테 + 소복한 밥
            var bowl = Path()
            bowl.move(to: CGPoint(x: r.minX + 1 * u, y: r.minY + 4 * u))
            bowl.addQuadCurve(to: CGPoint(x: r.maxX - 1 * u, y: r.minY + 4 * u), control: CGPoint(x: r.midX, y: r.maxY + 3 * u))
            bowl.closeSubpath()
            ctx.fill(Path(ellipseIn: CGRect(x: r.minX + 2.5 * u, y: r.minY - 0.5 * u, width: r.width - 5 * u, height: 8 * u)), with: .color(Self.rice))
            ctx.stroke(Path(ellipseIn: CGRect(x: r.minX + 2.5 * u, y: r.minY - 0.5 * u, width: r.width - 5 * u, height: 8 * u)), with: .color(ink.opacity(0.25)), lineWidth: 0.5 * u)
            ctx.fill(bowl, with: .color(Self.porcelain))
            ctx.stroke(bowl, with: .color(ink.opacity(0.5)), lineWidth: 0.6 * u)
            var rim = Path()
            rim.move(to: CGPoint(x: r.minX + 2 * u, y: r.minY + 6 * u)); rim.addQuadCurve(to: CGPoint(x: r.maxX - 2 * u, y: r.minY + 6 * u), control: CGPoint(x: r.midX, y: r.minY + 8 * u))
            ctx.stroke(rim, with: .color(Self.blueRim), lineWidth: 1 * u)
            for (dx, dy) in [(-2.5, 1.5), (0.5, 0.5), (2.5, 2.0)] {
                ctx.fill(Path(ellipseIn: CGRect(x: r.midX + CGFloat(dx) * u - 0.6 * u, y: r.minY + CGFloat(dy) * u, width: 1.2 * u, height: 0.8 * u)), with: .color(ink.opacity(0.18)))
            }
        case .kimchi:
            let plate = CGRect(x: r.minX, y: r.minY + 4 * u, width: r.width, height: 5 * u)
            ctx.fill(Path(ellipseIn: plate), with: .color(Self.porcelain))
            ctx.stroke(Path(ellipseIn: plate), with: .color(ink.opacity(0.4)), lineWidth: 0.6 * u)
            for (dx, w, h) in [(-3.0, 5.0, 4.5), (0.5, 6.0, 5.5), (3.5, 4.5, 4.0)] {
                ctx.fill(Path(ellipseIn: CGRect(x: r.midX + CGFloat(dx - w / 2) * u, y: plate.midY - CGFloat(h) * u, width: CGFloat(w) * u, height: CGFloat(h) * u)),
                         with: .color(Self.kimchi))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: r.midX - 1 * u, y: plate.midY - 4.5 * u, width: 2.4 * u, height: 1.4 * u)), with: .color(Color(red: 0.98, green: 0.92, blue: 0.75)))
        case .soup:
            var bowl = Path()
            bowl.move(to: CGPoint(x: r.minX + 1 * u, y: r.minY + 3.5 * u))
            bowl.addQuadCurve(to: CGPoint(x: r.maxX - 1 * u, y: r.minY + 3.5 * u), control: CGPoint(x: r.midX, y: r.maxY + 3 * u))
            bowl.closeSubpath()
            ctx.fill(bowl, with: .color(Self.soupBowl))
            let surface = CGRect(x: r.minX + 1 * u, y: r.minY + 1.5 * u, width: r.width - 2 * u, height: 4 * u)
            ctx.fill(Path(ellipseIn: surface), with: .color(Self.soup))
            ctx.stroke(Path(ellipseIn: surface), with: .color(Self.soupBowl), lineWidth: 0.8 * u)
            ctx.fill(Path(ellipseIn: CGRect(x: surface.midX - 3 * u, y: surface.midY - 0.8 * u, width: 2 * u, height: 1.4 * u)), with: .color(Color(red: 0.4, green: 0.7, blue: 0.3)))
            // 김
            for dx in [-2.5, 2.0] {
                var steam = Path()
                let x = r.midX + CGFloat(dx) * u
                steam.move(to: CGPoint(x: x, y: r.minY + 0.5 * u))
                steam.addQuadCurve(to: CGPoint(x: x, y: r.minY - 5 * u), control: CGPoint(x: x + 2 * u, y: r.minY - 2.5 * u))
                ctx.stroke(steam, with: .color(Color.white.opacity(0.7)), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round))
            }
        case .egg:
            let plate = CGRect(x: r.minX, y: r.minY + 4 * u, width: r.width, height: 5 * u)
            ctx.fill(Path(ellipseIn: plate), with: .color(Self.porcelain))
            ctx.stroke(Path(ellipseIn: plate), with: .color(ink.opacity(0.4)), lineWidth: 0.6 * u)
            for dx in [-3.2, 0.0, 3.2] {
                let roll = CGRect(x: r.midX + CGFloat(dx) * u - 1.5 * u, y: plate.midY - 5 * u, width: 3 * u, height: 5 * u)
                ctx.fill(Path(roundedRect: roll, cornerRadius: 1 * u), with: .color(Self.egg))
                ctx.stroke(Path(roundedRect: roll, cornerRadius: 1 * u), with: .color(Color(red: 0.85, green: 0.6, blue: 0.2)), lineWidth: 0.5 * u)
            }
        }
    }

    /// 그릇을 들썩: 제자리를 상판 색으로 덮고, 띄운 그릇과 흔들림 선을 그린다
    private func bounce(_ dishes: [Dish], lift: CGFloat, _ ctx: inout GraphicsContext, _ c: BuddyCanvas) {
        let u = c.u
        for d in dishes {
            ctx.fill(Path(roundedRect: dishRect(d, c).insetBy(dx: -0.5 * u, dy: -0.5 * u), cornerRadius: 2 * u), with: .color(Self.top))
        }
        for d in dishes {
            drawDish(d, lift: lift, &ctx, c)
            let r = dishRect(d, c)
            for side in [-1.0, 1.0] {
                var mark = Path()
                let x = r.midX + CGFloat(side) * (r.width / 2 + 1.5 * u)
                mark.move(to: CGPoint(x: x, y: r.midY - lift - 2 * u))
                mark.addLine(to: CGPoint(x: x + CGFloat(side) * 1.5 * u, y: r.midY - lift - 4 * u))
                ctx.stroke(mark, with: .color(BuddyCanvas.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
            }
        }
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        let jumping = Dish.allCases.filter { ($0.rawValue + frame) % 2 == 0 }
        bounce(jumping, lift: 5 * u, &ctx, c)
        // 밥알이 톡톡 튄다
        let bowl = dishRect(.rice, c)
        for k in 0..<5 {
            let x = bowl.midX + CGFloat(k - 2) * 3 * u + CGFloat(frame) * 1.5 * u
            let y = bowl.minY - (6 + CGFloat((k * 2 + frame * 3) % 5)) * u
            ctx.fill(Path(ellipseIn: CGRect(x: x - 0.8 * u, y: y - 0.5 * u, width: 1.6 * u, height: 1 * u)), with: .color(.white))
            ctx.stroke(Path(ellipseIn: CGRect(x: x - 0.8 * u, y: y - 0.5 * u, width: 1.6 * u, height: 1 * u)), with: .color(BuddyCanvas.ink.opacity(0.3)), lineWidth: 0.3 * u)
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        bounce(left ? [.rice, .kimchi] : [.soup, .egg], lift: 4.5 * c.u, &ctx, c)
    }

    /// 클릭 자리: 그릇 네 개 (왼쪽부터 밥·김치·국·계란말이)
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        Dish.allCases.map { dishRect($0, c) }
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        guard let d = Dish(rawValue: index) else { return }
        ctx.fill(Path(roundedRect: dishRect(d, c).insetBy(dx: -0.5 * c.u, dy: -0.5 * c.u), cornerRadius: 2 * c.u), with: .color(Self.top))
        drawDish(d, lift: 1.5 * c.u, glow: true, &ctx, c)
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: ["·", "🍚", "∴", "🥢"]
        case .fast: ["🍚", "!", "🥢", "∴"]
        case .blazing: ["🍚", "💥", "!!", "🥢"]
        }
    }
}
