import SwiftUI

/// 드럼: 앞발 아래 북 두 개(왼쪽·오른쪽)와 양옆 작은 심벌 두 개.
/// 칠 때 북면이 울리고(물결), 폭발하면 심벌이 번쩍이며 흔들린다.
nonisolated struct DrumProp: BuddyProp {
    let id = "drum"
    var name: String { String(localized: "드럼") }

    static let shell = Color(red: 0.80, green: 0.22, blue: 0.20)
    static let shellDark = Color(red: 0.55, green: 0.12, blue: 0.12)
    static let head = Color(red: 0.97, green: 0.95, blue: 0.90)
    static let rim = Color(red: 0.72, green: 0.74, blue: 0.78)
    static let brass = Color(red: 0.93, green: 0.74, blue: 0.28)

    /// 북면 (가로로 긴 타원). 위끝이 키보드 윗면 근처라 앞발이 북면에 닿는다.
    func drumHead(left: Bool, _ c: BuddyCanvas) -> CGRect {
        let cx = c.W / 2 + (left ? -18 : 18) * c.u
        return CGRect(x: cx - 16 * c.u, y: c.keyboardRect.minY - 1 * c.u, width: 32 * c.u, height: 9 * c.u)
    }

    /// 심벌 (양옆, 북보다 조금 위)
    func cymbal(left: Bool, _ c: BuddyCanvas) -> CGRect {
        let cx = left ? 8 * c.u : c.W - 8 * c.u
        return CGRect(x: cx - 8 * c.u, y: c.keyboardRect.minY - 6 * c.u, width: 16 * c.u, height: 5 * c.u)
    }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        // 심벌 받침대
        for left in [true, false] {
            let cy = cymbal(left: left, c)
            var stand = Path()
            stand.move(to: CGPoint(x: cy.midX, y: cy.midY)); stand.addLine(to: CGPoint(x: cy.midX, y: c.keyboardRect.maxY))
            stand.move(to: CGPoint(x: cy.midX - 4 * u, y: c.keyboardRect.maxY)); stand.addLine(to: CGPoint(x: cy.midX + 4 * u, y: c.keyboardRect.maxY))
            ctx.stroke(stand, with: .color(Self.rim), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
            drawCymbal(cy, color: Self.brass, &ctx, u)
        }
        // 북 두 개: 몸통 → 테두리 띠 → 북면
        for left in [true, false] {
            let h = drumHead(left: left, c)
            let body = CGRect(x: h.minX, y: h.midY, width: h.width, height: c.keyboardRect.maxY - h.midY)
            var shell = Path()
            shell.addRect(CGRect(x: body.minX, y: body.minY, width: body.width, height: body.height - h.height / 2))
            shell.addEllipse(in: CGRect(x: body.minX, y: body.maxY - h.height, width: h.width, height: h.height))
            ctx.fill(shell, with: .linearGradient(Gradient(colors: [Self.shell, Self.shellDark]),
                                                  startPoint: CGPoint(x: body.minX, y: 0), endPoint: CGPoint(x: body.maxX, y: 0)))
            // 줄(러그) 세 개
            for k in 0..<3 {
                let x = body.minX + body.width * (0.22 + 0.28 * CGFloat(k))
                var lug = Path()
                lug.move(to: CGPoint(x: x, y: body.minY + 2 * u)); lug.addLine(to: CGPoint(x: x, y: body.maxY - 3 * u))
                ctx.stroke(lug, with: .color(Self.rim.opacity(0.9)), lineWidth: 1 * u)
            }
            ctx.fill(Path(ellipseIn: h.insetBy(dx: -0.8 * u, dy: -0.8 * u)), with: .color(Self.rim))
            ctx.fill(Path(ellipseIn: h), with: .color(Self.head))
        }
    }

    private func drawCymbal(_ r: CGRect, color: Color, _ ctx: inout GraphicsContext, _ u: CGFloat) {
        ctx.fill(Path(ellipseIn: r), with: .color(color))
        ctx.stroke(Path(ellipseIn: r), with: .color(BuddyCanvas.ink.opacity(0.35)), lineWidth: 0.6 * u)
        ctx.fill(Path(ellipseIn: CGRect(x: r.midX - 1.5 * u, y: r.midY - 1 * u, width: 3 * u, height: 2 * u)), with: .color(BuddyCanvas.ink.opacity(0.5)))
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        // 심벌이 번갈아 기울며 번쩍
        for left in [true, false] {
            let r = cymbal(left: left, c)
            let tilt: CGFloat = ((frame == 0) == left ? -2.5 : 2.5) * u
            var p = Path(ellipseIn: r)
            p = p.applying(CGAffineTransform(translationX: 0, y: tilt))
            ctx.fill(p, with: .color(Color(red: 1, green: 0.93, blue: 0.5)))
            // 반짝임
            for k in 0..<3 {
                let a = Double(k) * 2.1 + Double(frame)
                var ray = Path()
                let o = CGPoint(x: r.midX, y: r.midY + tilt)
                ray.move(to: CGPoint(x: o.x + cos(a) * 9 * u, y: o.y + sin(a) * 5 * u))
                ray.addLine(to: CGPoint(x: o.x + cos(a) * 12 * u, y: o.y + sin(a) * 7 * u))
                ctx.stroke(ray, with: .color(BuddyCanvas.hot), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
            }
        }
        // 북면 여기저기 울림
        for left in [true, false] where (left ? 0 : 1) == frame {
            ctx.fill(Path(ellipseIn: drumHead(left: left, c).insetBy(dx: 3 * u, dy: 1.5 * u)), with: .color(BuddyCanvas.lit.opacity(0.8)))
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let h = drumHead(left: left, c), u = c.u
        ctx.fill(Path(ellipseIn: h.insetBy(dx: 2 * u, dy: 1 * u)), with: .color(BuddyCanvas.lit.opacity(0.7)))
        // 북면이 떨리는 물결 두 겹
        for k in 1...2 {
            let r = h.insetBy(dx: -CGFloat(k) * 2.5 * u, dy: -CGFloat(k) * 1.2 * u)
            var arc = Path()
            arc.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width / 2, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
            arc = arc.applying(CGAffineTransform(translationX: -r.midX, y: -r.midY).concatenating(CGAffineTransform(scaleX: 1, y: r.height / r.width)).concatenating(CGAffineTransform(translationX: r.midX, y: r.midY)))
            ctx.stroke(arc, with: .color(BuddyCanvas.ink.opacity(0.45 / Double(k))), style: StrokeStyle(lineWidth: 1 * u, lineCap: .round))
        }
    }

    /// 클릭 자리: 왼쪽 심벌, 왼쪽 북, 오른쪽 북, 오른쪽 심벌 (왼쪽부터)
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        [cymbal(left: true, c), drumHead(left: true, c), drumHead(left: false, c), cymbal(left: false, c)]
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let r = pads(canvas: c)[index]
        if index == 0 || index == 3 {
            drawCymbal(r, color: Color(red: 1, green: 0.9, blue: 0.45), &ctx, c.u)
        } else {
            ctx.fill(Path(ellipseIn: r), with: .color(BuddyCanvas.lit))
            ctx.stroke(Path(ellipseIn: r), with: .color(Self.rim), lineWidth: 0.8 * c.u)
        }
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: ["♪", "♫", "♩", "♪"]
        case .fast: ["♫", "♬", "!", "♪"]
        case .blazing: ["💥", "♬", "!!", "✱"]
        }
    }
}
