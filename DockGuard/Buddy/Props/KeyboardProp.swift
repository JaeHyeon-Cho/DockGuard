import SwiftUI

/// 미니 키보드 (기본). 2줄 5열 키, 칠 때 아래 줄 키에 불빛, 폭발하면 여기저기 불이 들어온다.
/// 색만 다른 키보드(핑크 등)는 `Palette`만 바꿔 만든다.
nonisolated struct KeyboardProp: BuddyProp {
    struct Palette: Sendable {
        var board: Color
        var keycap: Color
        var lit: Color
        /// 키 위 작은 무늬 (핑크 키보드의 하트 등). 없으면 nil.
        var accent: Color? = nil
    }

    static let standard = Palette(board: BuddyCanvas.board, keycap: BuddyCanvas.keycap, lit: BuddyCanvas.lit)
    static let pink = Palette(board: Color(red: 0.96, green: 0.62, blue: 0.75),
                              keycap: Color(red: 1.0, green: 0.93, blue: 0.96),
                              lit: Color(red: 1.0, green: 0.45, blue: 0.65),
                              accent: Color(red: 0.95, green: 0.45, blue: 0.62))

    let id: String
    private let nameKey: Name
    private let palette: Palette

    private enum Name { case standard, pink }

    /// 기본 키보드
    init() { id = "keyboard"; nameKey = .standard; palette = Self.standard }
    private init(id: String, name: Name, palette: Palette) { self.id = id; nameKey = name; self.palette = palette }
    /// 핑크 키보드
    static let pinkKeyboard = KeyboardProp(id: "pinkkeyboard", name: .pink, palette: pink)

    var name: String {
        switch nameKey {
        case .standard: String(localized: "키보드")
        case .pink: String(localized: "핑크 키보드")
        }
    }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: c.keyboardRect, cornerRadius: 4 * c.u), with: .color(palette.board))
        for key in pads(canvas: c) {
            ctx.fill(Path(roundedRect: key, cornerRadius: 1 * c.u), with: .color(palette.keycap.opacity(0.9)))
        }
        // 무늬: 가운데 아래 키(스페이스 자리)에 작은 하트
        if let accent = palette.accent {
            let k = c.keyRect(row: KeyPad.rows - 1, col: KeyPad.cols / 2)
            heart(at: CGPoint(x: k.midX, y: k.midY), size: min(k.width, k.height) * 0.28, color: accent, &ctx)
        }
    }

    private func heart(at p: CGPoint, size s: CGFloat, color: Color, _ ctx: inout GraphicsContext) {
        var h = Path()
        h.move(to: CGPoint(x: p.x, y: p.y + s * 0.9))
        h.addCurve(to: CGPoint(x: p.x, y: p.y - s * 0.3), control1: CGPoint(x: p.x - s * 1.3, y: p.y), control2: CGPoint(x: p.x - s * 0.6, y: p.y - s * 1.1))
        h.addCurve(to: CGPoint(x: p.x, y: p.y + s * 0.9), control1: CGPoint(x: p.x + s * 0.6, y: p.y - s * 1.1), control2: CGPoint(x: p.x + s * 1.3, y: p.y))
        ctx.fill(h, with: .color(color))
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        for row in 0..<KeyPad.rows {
            for col in 0..<KeyPad.cols where (row * 2 + col + frame) % 3 == 0 {
                ctx.fill(Path(roundedRect: c.keyRect(row: row, col: col), cornerRadius: 1 * c.u), with: .color(palette.lit))
            }
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: c.keyRect(row: KeyPad.rows - 1, col: left ? 1 : KeyPad.cols - 2), cornerRadius: 1 * c.u),
                 with: .color(palette.lit))
    }

    /// 키 자리 (줄마다 왼쪽부터: 0…4 윗줄, 5…9 아랫줄)
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        (0..<KeyPad.rows).flatMap { row in (0..<KeyPad.cols).map { col in c.keyRect(row: row, col: col) } }
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: pads(canvas: c)[index], cornerRadius: 1 * c.u), with: .color(palette.lit))
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: palette.accent == nil ? ["a", "s", "d", "f", "j", "k", "l", ";"] : ["♡", "a", "s", "♡", "j", "k"]
        case .fast: palette.accent == nil ? ["!", "j", "k", "?", "f", "!"] : ["♡", "!", "j", "♥", "k", "!"]
        case .blazing: palette.accent == nil ? ["✱", "!!", "💥", "!", "✱", "⚡︎"] : ["💖", "!!", "♥", "✱", "💗", "!"]
        }
    }
}
