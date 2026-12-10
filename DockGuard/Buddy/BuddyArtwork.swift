import SwiftUI

/// Dock 친구 그림 — 미니 키보드를 앞발로 두드리는 고양이 (원작, 도형으로 그림).
///
/// 부품마다 **캔버스 전체 크기의 투명 이미지**로 한 번씩만 그리고(`ImageRenderer`),
/// 화면에서는 부품 레이어를 겹쳐 Core Animation으로 움직인다 (PLAN.md 11.3, 11.4 실험 4).
/// 그림을 바꿔 끼울 때는 이 파일만 바꾸면 된다.

/// 머리 표정
nonisolated enum BuddyFace: String, Sendable, CaseIterable {
    case normal, blink, focused, intense, sleepy, surprised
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

    var body: some View {
        Canvas { ctx, size in BuddyDrawing(size: size).draw(part, in: &ctx) }
    }
}

/// 실제 그리기. 96pt 캔버스 기준 단위 `u`로 그려서 크기를 바꿔도 비율이 같다.
private nonisolated struct BuddyDrawing {
    let W: CGFloat, H: CGFloat, u: CGFloat

    init(size: CGSize) {
        W = size.width; H = size.height; u = size.width / 96
    }

    static let fur1 = Color(red: 0.99, green: 0.79, blue: 0.52)
    static let fur2 = Color(red: 0.94, green: 0.60, blue: 0.33)
    static let ink = Color(red: 0.22, green: 0.15, blue: 0.12)
    static let board = Color(red: 0.24, green: 0.26, blue: 0.32)
    static let keycap = Color(red: 0.88, green: 0.90, blue: 0.95)
    static let lit = Color(red: 1, green: 0.85, blue: 0.4)
    static let hot = Color(red: 1.0, green: 0.42, blue: 0.18)

    /// 키보드 자리
    var keyboardRect: CGRect { CGRect(x: 8 * u, y: H - 26 * u, width: 80 * u, height: 20 * u) }

    /// 키 하나의 자리 (8열 3줄)
    func keyRect(row: Int, col: Int) -> CGRect {
        let kb = keyboardRect
        return CGRect(x: kb.minX + 4 * u + CGFloat(col) * 9 * u, y: kb.minY + 3 * u + CGFloat(row) * 5.4 * u, width: 7.4 * u, height: 4 * u)
    }

    func draw(_ part: BuddyPart, in ctx: inout GraphicsContext) {
        switch part {
        case .flames(let frame): flames(frame, &ctx)
        case .head(let face): head(face, &ctx)
        case .keyboard: keyboard(hot: nil, &ctx)
        case .hotKeys(let frame): keyboard(hot: frame, &ctx)
        case .keyLight(let left):
            ctx.fill(Path(roundedRect: keyRect(row: 1, col: left ? 2 : 5), cornerRadius: 1 * u), with: .color(Self.lit))
        case .paw(let left): paw(left, &ctx)
        case .speedLines(let left): speedLines(left, &ctx)
        }
    }

    private func flames(_ frame: Int, _ ctx: inout GraphicsContext) {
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
            ctx.fill(p, with: .linearGradient(Gradient(colors: [Color.yellow, Self.hot, Color.red.opacity(0)]),
                                             startPoint: base, endPoint: CGPoint(x: base.x, y: base.y - h)))
        }
    }

    private func head(_ face: BuddyFace, _ ctx: inout GraphicsContext) {
        let sleepy = face == .sleepy
        let headH = (sleepy ? 30 : 40) * u
        let headW = 52 * u
        let headY = H - 26 * u - headH + (sleepy ? 8 * u : 0)
        let head = CGRect(x: W / 2 - headW / 2, y: headY, width: headW, height: headH)

        for side in [-1.0, 1.0] {
            var ear = Path()
            let ex = W / 2 + side * 16 * u
            ear.move(to: CGPoint(x: ex - 8 * u, y: head.minY + 8 * u))
            ear.addLine(to: CGPoint(x: ex + side * 2 * u, y: head.minY - 8 * u))
            ear.addLine(to: CGPoint(x: ex + 8 * u, y: head.minY + 6 * u))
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
                ctx.stroke(a, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round))
            case .focused, .intense:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.6 * u, y: eyeY - 2.6 * u, width: 5.2 * u, height: 5.2 * u)), with: .color(Self.ink))
                var brow = Path()
                brow.move(to: CGPoint(x: ex - side * 5 * u, y: eyeY - 7 * u))
                brow.addLine(to: CGPoint(x: ex + side * 3 * u, y: eyeY - 4.5 * u))
                ctx.stroke(brow, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round))
            case .surprised:
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 3.4 * u, y: eyeY - 3.4 * u, width: 6.8 * u, height: 6.8 * u)), with: .color(Self.ink))
            case .normal:
                ctx.fill(Path(roundedRect: CGRect(x: ex - 2.2 * u, y: eyeY - 3.5 * u, width: 4.4 * u, height: 7 * u), cornerRadius: 2.2 * u), with: .color(Self.ink))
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
            ctx.stroke(m, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            ctx.fill(Path(roundedRect: CGRect(x: W / 2 + 0.5 * u, y: mouthY, width: 3.6 * u, height: 4 * u), cornerRadius: 1.8 * u),
                     with: .color(Color(red: 0.95, green: 0.35, blue: 0.4)))
        case .surprised:
            ctx.stroke(Path(ellipseIn: CGRect(x: W / 2 - 2.2 * u, y: mouthY - 1 * u, width: 4.4 * u, height: 4.4 * u)),
                       with: .color(Self.ink), lineWidth: 1.4 * u)
        case .sleepy:
            break
        case .normal, .blink, .focused:
            var m = Path()
            m.move(to: CGPoint(x: W / 2 - 3 * u, y: mouthY))
            m.addQuadCurve(to: CGPoint(x: W / 2, y: mouthY), control: CGPoint(x: W / 2 - 1.5 * u, y: mouthY + 2.5 * u))
            m.addQuadCurve(to: CGPoint(x: W / 2 + 3 * u, y: mouthY), control: CGPoint(x: W / 2 + 1.5 * u, y: mouthY + 2.5 * u))
            ctx.stroke(m, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.4 * u, lineCap: .round))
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
            let t = ctx.resolve(Text(verbatim: "z z").font(.system(size: 9 * u, weight: .bold, design: .rounded)).foregroundColor(Self.ink.opacity(0.6)))
            ctx.draw(t, at: CGPoint(x: head.maxX + 2 * u, y: head.minY - 2 * u))
        }
    }

    private func keyboard(hot frame: Int?, _ ctx: inout GraphicsContext) {
        let kb = keyboardRect
        if frame == nil {
            ctx.fill(Path(roundedRect: kb, cornerRadius: 4 * u), with: .color(Self.board))
        }
        for row in 0..<3 {
            for col in 0..<8 {
                let key = keyRect(row: row, col: col)
                if let frame {
                    // 불 들어온 키만 (보통 키보드 위에 겹침)
                    if (row * 3 + col + frame) % 4 == 0 {
                        ctx.fill(Path(roundedRect: key, cornerRadius: 1 * u), with: .color(Self.lit))
                    }
                } else {
                    ctx.fill(Path(roundedRect: key, cornerRadius: 1 * u), with: .color(Self.keycap.opacity(0.85)))
                }
            }
        }
    }

    private func paw(_ left: Bool, _ ctx: inout GraphicsContext) {
        let side: CGFloat = left ? -1 : 1
        let px = W / 2 + side * 17 * u
        let py = keyboardRect.minY - 2 * u
        let rect = CGRect(x: px - 7 * u, y: py - 5 * u, width: 14 * u, height: 10 * u)
        ctx.fill(Path(ellipseIn: rect), with: .color(Self.fur1))
        ctx.stroke(Path(ellipseIn: rect), with: .color(Self.fur2), lineWidth: 1 * u)
    }

    private func speedLines(_ left: Bool, _ ctx: inout GraphicsContext) {
        let side: CGFloat = left ? -1 : 1
        let px = W / 2 + side * 17 * u
        let py = keyboardRect.minY - (2 + BuddyGeometry.pawLift) * u
        for k in 0..<2 {
            var line = Path()
            let lx = px + side * (10 + CGFloat(k) * 4) * u
            line.move(to: CGPoint(x: lx, y: py - 6 * u)); line.addLine(to: CGPoint(x: lx, y: py + 2 * u))
            ctx.stroke(line, with: .color(Self.ink.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))
        }
    }
}

/// 움직임에 쓰는 치수 (96pt 기준 단위)
nonisolated enum BuddyGeometry {
    /// 앞발을 들 때 올리는 높이
    static let pawLift: CGFloat = 11
    /// 튀는 글자가 시작하는 자리 (가운데에서 좌우로, 키보드 위에서)
    static let sparkX: CGFloat = 36
    static let sparkY: CGFloat = 32
}
