import SwiftUI

/// Dock 친구 그림 부품.
///
/// 부품마다 **캔버스 전체 크기의 투명 이미지**로 한 번씩만 그리고(`ImageRenderer`),
/// 화면에서는 부품 레이어를 겹쳐 Core Animation으로 움직인다 (PLAN.md 11.3, 11.4 실험 4).
/// 머리·앞발은 펫(`BuddyCharacter`)이 그리고, 키보드·불꽃 같은 소품은 모든 펫이 함께 쓴다.

/// 머리 표정
nonisolated enum BuddyFace: String, Sendable, CaseIterable {
    case normal, blink, focused, intense, sleepy, surprised
    /// 배고픔 (키우기에서 굶었을 때, PLAN.md 18) — 처진 눈썹, 축 늘어진 입, 침
    case hungry
}

/// 그림 부품
nonisolated enum BuddyPart: Hashable, Sendable {
    /// 등 뒤 불꽃 (폭발 단계). 두 장을 번갈아 보여 일렁이게
    case flames(frame: Int)
    case head(BuddyFace)
    case keyboard
    /// 폭발 단계에서 여기저기 불이 들어온 키보드 (두 장)
    case hotKeys(frame: Int)
    /// 누른 키 불빛 (왼발·오른발 자리)
    case keyLight(left: Bool)
    /// 앞발 (키보드에 닿은 위치로 그림. 들 때는 레이어를 위로 옮김)
    case paw(left: Bool)
    /// 빠름 이상에서 든 발 옆 속도선
    case speedLines(left: Bool)
}

struct BuddyArtwork: View {
    var part: BuddyPart
    var character: any BuddyCharacter = BuddyCharacters.defaultCharacter

    var body: some View {
        Canvas { ctx, size in
            BuddyPartDrawing(canvas: BuddyCanvas(size: size), character: character).draw(part, in: &ctx)
        }
    }
}

/// 부품 그리기: 머리·앞발은 펫이, 나머지(불꽃·키보드·키 불빛·속도선)는 모든 펫이 함께 쓰는 그림.
private nonisolated struct BuddyPartDrawing {
    let canvas: BuddyCanvas
    let character: any BuddyCharacter

    func draw(_ part: BuddyPart, in ctx: inout GraphicsContext) {
        let c = canvas
        switch part {
        case .flames(let frame): flames(frame, &ctx)
        case .head(let face): character.drawHead(face, in: &ctx, canvas: c)
        case .keyboard: keyboard(hot: nil, &ctx)
        case .hotKeys(let frame): keyboard(hot: frame, &ctx)
        case .keyLight(let left):
            ctx.fill(Path(roundedRect: c.keyRect(row: KeyPad.rows - 1, col: left ? 1 : KeyPad.cols - 2), cornerRadius: 1 * c.u), with: .color(BuddyCanvas.lit))
        case .paw(let left): character.drawPaw(left: left, in: &ctx, canvas: c)
        case .speedLines(let left): speedLines(left, &ctx)
        }
    }

    private func flames(_ frame: Int, _ ctx: inout GraphicsContext) {
        let (W, H, u) = (canvas.W, canvas.H, canvas.u)
        for (i, dx) in [-26.0, -12, 0, 12, 26].enumerated() {
            let h = (34 + Double((i * 7 + frame * 5) % 14)) * u
            let w = 18 * u
            let base = CGPoint(x: W / 2 + dx * u, y: H - 30 * u)
            var p = Path()
            p.move(to: CGPoint(x: base.x - w / 2, y: base.y))
            p.addQuadCurve(to: CGPoint(x: base.x + (frame % 2 == 0 ? 3 : -3) * u, y: base.y - h),
                           control: CGPoint(x: base.x - w, y: base.y - h * 0.5))
            p.addQuadCurve(to: CGPoint(x: base.x + w / 2, y: base.y),
                           control: CGPoint(x: base.x + w, y: base.y - h * 0.5))
            ctx.fill(p, with: .linearGradient(Gradient(colors: [Color.yellow, BuddyCanvas.hot, Color.red.opacity(0)]),
                                             startPoint: base, endPoint: CGPoint(x: base.x, y: base.y - h)))
        }
    }

    private func keyboard(hot frame: Int?, _ ctx: inout GraphicsContext) {
        let u = canvas.u
        if frame == nil {
            ctx.fill(Path(roundedRect: canvas.keyboardRect, cornerRadius: 4 * u), with: .color(BuddyCanvas.board))
        }
        for row in 0..<KeyPad.rows {
            for col in 0..<KeyPad.cols {
                let key = canvas.keyRect(row: row, col: col)
                if let frame {
                    // 불 들어온 키만 (보통 키보드 위에 겹침)
                    if (row * 2 + col + frame) % 3 == 0 {
                        ctx.fill(Path(roundedRect: key, cornerRadius: 1 * u), with: .color(BuddyCanvas.lit))
                    }
                } else {
                    ctx.fill(Path(roundedRect: key, cornerRadius: 1 * u), with: .color(BuddyCanvas.keycap.opacity(0.85)))
                }
            }
        }
    }

    /// 든 발 옆 속도선 (펫의 앞발 자리·드는 높이를 따름)
    private func speedLines(_ left: Bool, _ ctx: inout GraphicsContext) {
        let u = canvas.u, g = character.geometry
        let side: CGFloat = left ? -1 : 1
        let paw = canvas.pawCenter(left: left, geometry: g)
        let py = paw.y - g.pawLift * u
        for k in 0..<2 {
            var line = Path()
            let lx = paw.x + side * (10 + CGFloat(k) * 4) * u
            line.move(to: CGPoint(x: lx, y: py - 6 * u)); line.addLine(to: CGPoint(x: lx, y: py + 2 * u))
            ctx.stroke(line, with: .color(BuddyCanvas.ink.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
        }
    }
}
