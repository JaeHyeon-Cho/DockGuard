import SwiftUI

/// 피아노 건반: 나무 틀 안에 흰 건반 7개(도~시)와 검은 건반 5개.
/// 칠 때 앞발 아래 흰 건반이 눌려 밝아지고, 폭발하면 여기저기 건반에 불이 들어오며 음표가 뜬다.
nonisolated struct PianoProp: BuddyProp {
    let id = "piano"
    var name: String { String(localized: "피아노") }

    static let wood = Color(red: 0.20, green: 0.12, blue: 0.10)
    static let woodLight = Color(red: 0.36, green: 0.22, blue: 0.16)
    static let ivory = Color(red: 0.99, green: 0.98, blue: 0.95)
    static let ebony = Color(red: 0.10, green: 0.10, blue: 0.12)
    static let whiteCount = 7
    /// 검은 건반이 붙는 흰 건반 (그 오른쪽 경계에): 도·레·파·솔·라
    static let blackAfter = [0, 1, 3, 4, 5]

    /// 건반이 놓이는 안쪽 (틀 가장자리에서 가로 3u, 위 4u·아래 2u 안)
    private func keyArea(_ c: BuddyCanvas) -> CGRect {
        let r = c.keyboardRect
        return CGRect(x: r.minX + 3 * c.u, y: r.minY + 4 * c.u, width: r.width - 6 * c.u, height: r.height - 6 * c.u)
    }

    private func whiteKey(_ i: Int, _ c: BuddyCanvas) -> CGRect {
        let a = keyArea(c), w = a.width / CGFloat(Self.whiteCount)
        return CGRect(x: a.minX + CGFloat(i) * w, y: a.minY, width: w, height: a.height)
    }

    private func blackKey(after i: Int, _ c: BuddyCanvas) -> CGRect {
        let wk = whiteKey(i, c), w = wk.width * 0.6
        return CGRect(x: wk.maxX - w / 2, y: wk.minY, width: w, height: wk.height * 0.6)
    }

    /// 그 앞발 아래 흰 건반
    private func keyUnderPaw(left: Bool, _ c: BuddyCanvas) -> Int {
        let a = keyArea(c), x = c.W / 2 + (left ? -17 : 17) * c.u
        return min(max(Int((x - a.minX) / (a.width / CGFloat(Self.whiteCount))), 0), Self.whiteCount - 1)
    }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        // 나무 틀 (위쪽 덮개 띠는 조금 밝게)
        ctx.fill(Path(roundedRect: c.keyboardRect, cornerRadius: 3 * u), with: .color(Self.wood))
        ctx.fill(Path(roundedRect: CGRect(x: c.keyboardRect.minX, y: c.keyboardRect.minY, width: c.keyboardRect.width, height: 3.5 * u), cornerRadius: 2 * u),
                 with: .color(Self.woodLight))
        for i in 0..<Self.whiteCount { drawWhite(i, color: Self.ivory, &ctx, c) }
        for i in Self.blackAfter { ctx.fill(Path(roundedRect: blackKey(after: i, c), cornerRadius: 0.8 * u), with: .color(Self.ebony)) }
    }

    private func drawWhite(_ i: Int, color: Color, _ ctx: inout GraphicsContext, _ c: BuddyCanvas) {
        let r = whiteKey(i, c).insetBy(dx: 0.4 * c.u, dy: 0)
        ctx.fill(Path(roundedRect: r, cornerRadius: 0.8 * c.u), with: .color(color))
        ctx.stroke(Path(roundedRect: r, cornerRadius: 0.8 * c.u), with: .color(BuddyCanvas.ink.opacity(0.25)), lineWidth: 0.4 * c.u)
    }

    /// 흰 건반에 색을 칠하고 그 위 검은 건반을 다시 얹는다 (검은 건반이 가리는 모습 그대로)
    private func light(_ keys: [Int], color: Color, _ ctx: inout GraphicsContext, _ c: BuddyCanvas) {
        for i in keys { drawWhite(i, color: color, &ctx, c) }
        for i in Self.blackAfter where keys.contains(i) || keys.contains(i + 1) {
            ctx.fill(Path(roundedRect: blackKey(after: i, c), cornerRadius: 0.8 * c.u), with: .color(Self.ebony))
        }
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        let u = c.u
        light((0..<Self.whiteCount).filter { ($0 + frame) % 2 == 0 }, color: BuddyCanvas.lit, &ctx, c)
        // 건반 위로 작은 음표가 번갈아
        for k in 0..<3 {
            let x = c.keyboardRect.minX + c.keyboardRect.width * (0.2 + 0.3 * CGFloat(k)) + CGFloat(frame) * 4 * u
            let y = c.keyboardRect.minY - (4 + CGFloat((k + frame) % 2) * 3) * u
            ctx.fill(Path(ellipseIn: CGRect(x: x - 1.6 * u, y: y - 1.2 * u, width: 3.2 * u, height: 2.4 * u)), with: .color(BuddyCanvas.hot))
            var stem = Path()
            stem.move(to: CGPoint(x: x + 1.4 * u, y: y)); stem.addLine(to: CGPoint(x: x + 1.4 * u, y: y - 5 * u))
            ctx.stroke(stem, with: .color(BuddyCanvas.hot), lineWidth: 0.8 * u)
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        light([keyUnderPaw(left: left, c)], color: BuddyCanvas.lit, &ctx, c)
    }

    /// 클릭 자리: 흰 건반 7개 (왼쪽부터 도~시). 검은 건반을 눌러도 그 아래 흰 건반.
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        (0..<Self.whiteCount).map { whiteKey($0, c) }
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        light([index], color: BuddyCanvas.lit, &ctx, c)
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: ["♩", "♪", "♫", "♪"]
        case .fast: ["♪", "♫", "♬", "!"]
        case .blazing: ["♬", "💥", "!!", "♬"]
        }
    }
}
