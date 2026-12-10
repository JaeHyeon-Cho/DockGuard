import SwiftUI

/// 다다미: 짚 결이 있는 연두빛 돗자리, 긴 쪽 가장자리에 검은 천 테두리.
/// 칠 때 앞발 아래에서 먼지가 폴삭, 폭발하면 먼지 구름과 짚 부스러기가 날린다.
nonisolated struct TatamiProp: BuddyProp {
    let id = "tatami"
    var name: String { String(localized: "다다미") }

    static let straw = Color(red: 0.78, green: 0.80, blue: 0.55)
    static let strawDark = Color(red: 0.64, green: 0.67, blue: 0.42)
    static let border = Color(red: 0.17, green: 0.20, blue: 0.22)
    static let dust = Color(red: 0.86, green: 0.82, blue: 0.72)
    static let cols = 4

    /// 돗자리 (조금 비스듬히 본 모습: 위가 살짝 좁은 사다리꼴)
    private func mat(_ c: BuddyCanvas) -> (top: CGRect, path: Path) {
        let r = c.keyboardRect.insetBy(dx: -2 * c.u, dy: 0)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 4 * c.u, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - 4 * c.u, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return (r, p)
    }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u, (r, shape) = mat(c)
        ctx.fill(shape, with: .linearGradient(Gradient(colors: [Self.straw, Self.strawDark]),
                                              startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        // 짚 결 (가로줄)
        var weave = Path()
        var y = r.minY + 2.5 * u
        while y < r.maxY - 2 * u {
            let t = (y - r.minY) / r.height
            weave.move(to: CGPoint(x: r.minX + (4 - 4 * t) * u + 1 * u, y: y))
            weave.addLine(to: CGPoint(x: r.maxX - (4 - 4 * t) * u - 1 * u, y: y))
            y += 2 * u
        }
        ctx.stroke(weave, with: .color(Self.strawDark.opacity(0.55)), lineWidth: 0.5 * u)
        // 칸 나눔 (클릭 자리를 은근히 보여 줌)
        for k in 1..<Self.cols {
            let x = r.minX + r.width * CGFloat(k) / CGFloat(Self.cols)
            var seam = Path()
            seam.move(to: CGPoint(x: x + (x - c.W / 2) * -0.05, y: r.minY + 4 * u)); seam.addLine(to: CGPoint(x: x, y: r.maxY - 4 * u))
            ctx.stroke(seam, with: .color(Self.strawDark.opacity(0.7)), style: StrokeStyle(lineWidth: 0.6 * u, dash: [1.5 * u, 1.5 * u]))
        }
        // 검은 천 테두리 (위·아래)
        ctx.fill(Path(CGRect(x: r.minX + 4 * u, y: r.minY, width: r.width - 8 * u, height: 3 * u)), with: .color(Self.border))
        ctx.fill(Path(CGRect(x: r.minX, y: r.maxY - 3 * u, width: r.width, height: 3 * u)), with: .color(Self.border))
        ctx.stroke(shape, with: .color(BuddyCanvas.ink.opacity(0.4)), lineWidth: 0.6 * u)
    }

    /// 먼지 한 무더기
    private func puff(at p: CGPoint, size s: CGFloat, alpha: Double, _ ctx: inout GraphicsContext, _ u: CGFloat) {
        for (dx, dy, r) in [(-4.0, 0.0, 3.0), (0, -2, 3.6), (4, 0, 3.0), (-1.5, 1.5, 2.4), (2, 1.5, 2.4)] {
            let rr = CGFloat(r) * s * u
            ctx.fill(Path(ellipseIn: CGRect(x: p.x + CGFloat(dx) * s * u - rr, y: p.y + CGFloat(dy) * s * u - rr, width: rr * 2, height: rr * 2)),
                     with: .color(Self.dust.opacity(alpha)))
        }
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u, r = c.keyboardRect
        // 먼지 구름이 번갈아 일고, 짚 부스러기가 튄다
        for k in 0..<4 where (k + frame) % 2 == 0 {
            let x = r.minX + r.width * (0.12 + 0.25 * CGFloat(k))
            puff(at: CGPoint(x: x, y: r.minY - 1 * u), size: 1.1, alpha: 0.85, &ctx, u)
        }
        for k in 0..<5 {
            let x = r.minX + r.width * (0.1 + 0.2 * CGFloat(k)) + CGFloat(frame) * 3 * u
            let y = r.minY - (6 + CGFloat((k * 3 + frame * 2) % 5)) * u
            var bit = Path()
            bit.move(to: CGPoint(x: x, y: y)); bit.addLine(to: CGPoint(x: x + 2.5 * u, y: y - (k % 2 == 0 ? 1 : -1) * u))
            ctx.stroke(bit, with: .color(Self.strawDark), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        let x = c.W / 2 + (left ? -17 : 17) * u
        puff(at: CGPoint(x: x, y: c.keyboardRect.minY + 1 * u), size: 0.9, alpha: 0.9, &ctx, u)
    }

    /// 클릭 자리: 돗자리를 가로 네 칸으로 (왼쪽부터)
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        let r = c.keyboardRect.insetBy(dx: 0, dy: 3 * c.u)
        let w = r.width / CGFloat(Self.cols)
        return (0..<Self.cols).map { CGRect(x: r.minX + CGFloat($0) * w + 0.8 * c.u, y: r.minY, width: w - 1.6 * c.u, height: r.height) }
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let r = pads(canvas: c)[index], u = c.u
        // 눌린 자리: 살짝 밝아지고 가운데가 움푹(어두운 타원)
        ctx.fill(Path(roundedRect: r, cornerRadius: 1.5 * u), with: .color(BuddyCanvas.lit.opacity(0.55)))
        ctx.fill(Path(ellipseIn: r.insetBy(dx: r.width * 0.25, dy: r.height * 0.28)), with: .color(Self.strawDark.opacity(0.6)))
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: ["·", "∴", "˚", "·"]
        case .fast: ["∴", "!", "˚", "∵"]
        case .blazing: ["💨", "!!", "✱", "💨"]
        }
    }
}
