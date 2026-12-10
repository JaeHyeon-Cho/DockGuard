import SwiftUI

/// 미니 키보드 (기본). 2줄 5열 키, 칠 때 아래 줄 키에 불빛, 폭발하면 여기저기 불이 들어온다.
nonisolated struct KeyboardProp: BuddyProp {
    let id = "keyboard"
    var name: String { String(localized: "키보드") }

    func draw(in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: c.keyboardRect, cornerRadius: 4 * c.u), with: .color(BuddyCanvas.board))
        for key in pads(canvas: c) {
            ctx.fill(Path(roundedRect: key, cornerRadius: 1 * c.u), with: .color(BuddyCanvas.keycap.opacity(0.85)))
        }
    }

    func drawHot(frame: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        for row in 0..<KeyPad.rows {
            for col in 0..<KeyPad.cols where (row * 2 + col + frame) % 3 == 0 {
                ctx.fill(Path(roundedRect: c.keyRect(row: row, col: col), cornerRadius: 1 * c.u), with: .color(BuddyCanvas.lit))
            }
        }
    }

    func drawHit(left: Bool, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: c.keyRect(row: KeyPad.rows - 1, col: left ? 1 : KeyPad.cols - 2), cornerRadius: 1 * c.u),
                 with: .color(BuddyCanvas.lit))
    }

    /// 키 자리 (줄마다 왼쪽부터: 0…4 윗줄, 5…9 아랫줄)
    func pads(canvas c: BuddyCanvas) -> [CGRect] {
        (0..<KeyPad.rows).flatMap { row in (0..<KeyPad.cols).map { col in c.keyRect(row: row, col: col) } }
    }

    func drawPadLit(_ index: Int, in ctx: inout GraphicsContext, canvas c: BuddyCanvas) {
        ctx.fill(Path(roundedRect: pads(canvas: c)[index], cornerRadius: 1 * c.u), with: .color(BuddyCanvas.lit))
    }

    func sparks(_ heat: BuddyHeat) -> [String] {
        switch heat {
        case .normal: ["a", "s", "d", "f", "j", "k", "l", ";"]
        case .fast: ["!", "j", "k", "?", "f", "!"]
        case .blazing: ["✱", "!!", "💥", "!", "✱", "⚡︎"]
        }
    }
}
