import SwiftUI

/// 키우기를 켜면 친구 창이 가로로 넓어진다: 왼쪽에 밥그릇, 가운데 펫(96), 오른쪽에 똥 (PLAN.md 18.4).
/// 좌표는 넓어진 창(128 × 96) 기준 단위, 위가 0. `u` = 창 높이 / 96.
nonisolated enum NurtureLayout {
    /// 펫 양옆에 붙는 폭
    static let side: CGFloat = 16
    /// 넓어진 창의 기준 크기
    static let size = CGSize(width: 96 + side * 2, height: 96)

    static let bowlCenter = CGPoint(x: 11, y: 80)
    static let bowlSize = CGSize(width: 15, height: 7)
    /// 다음 밥까지 진행 막대
    static var progressBar: CGRect {
        CGRect(x: bowlCenter.x - bowlSize.width / 2, y: bowlCenter.y + bowlSize.height / 2 + 2, width: bowlSize.width, height: 1.6)
    }
    /// 밥 개수(×3) 글자가 시작하는 자리
    static let countAnchor = CGPoint(x: bowlCenter.x + bowlSize.width / 2 + 1, y: bowlCenter.y - bowlSize.height / 2 - 5)
    /// 클릭으로 밥을 주는 자리 (그릇·밥·진행 막대를 넉넉히)
    static let bowlHit = CGRect(x: 1, y: 64, width: 21, height: 27)

    /// 똥이 놓이는 자리 (쌓이는 순서)
    static let poopSpots = [CGPoint(x: 119, y: 86), CGPoint(x: 111, y: 90), CGPoint(x: 121, y: 75)]
    /// 똥 한 개 그림의 크기 (가운데 아래쪽이 `poopSpots`)
    static let poopBox = CGSize(width: 14, height: 14)
    static func poopRect(_ i: Int) -> CGRect {
        let s = poopSpots[i]
        return CGRect(x: s.x - poopBox.width / 2, y: s.y - poopBox.height * 0.75, width: poopBox.width, height: poopBox.height)
    }

    enum Hit: Equatable { case bowl, poop }

    /// 창 안의 점(위가 0, `u` 배율)이 밥그릇·똥 자리인지. `poops`는 지금 화면에 있는 똥 수.
    static func hit(_ p: CGPoint, u: CGFloat, poops: Int) -> Hit? {
        let q = CGPoint(x: p.x / u, y: p.y / u)
        if bowlHit.contains(q) { return .bowl }
        for i in 0..<min(poops, poopSpots.count) where poopRect(i).insetBy(dx: -1.5, dy: -1.5).contains(q) { return .poop }
        return nil
    }
}

/// 키우기 그림 부품
nonisolated enum NurturePart: Hashable, Sendable {
    /// 밥그릇 (창 전체 크기 캔버스)
    case bowl(full: Bool)
    /// 똥 한 개 (`poopBox` 크기 캔버스)
    case poop
}

struct NurtureArtwork: View {
    var part: NurturePart

    var body: some View {
        Canvas { ctx, size in
            switch part {
            case .bowl(let full): Self.bowl(&ctx, u: size.height / NurtureLayout.size.height, full: full)
            case .poop: Self.poop(&ctx, u: size.height / NurtureLayout.poopBox.height)
            }
        }
    }

    private static func bowl(_ ctx: inout GraphicsContext, u: CGFloat, full: Bool) {
        let c = CGPoint(x: NurtureLayout.bowlCenter.x * u, y: NurtureLayout.bowlCenter.y * u)
        let w = NurtureLayout.bowlSize.width * u, h = NurtureLayout.bowlSize.height * u
        if full {   // 소복한 흰 밥
            let mound = Path(ellipseIn: CGRect(x: c.x - w / 2 + 1.5 * u, y: c.y - h / 2 - 4 * u, width: w - 3 * u, height: 8 * u))
            ctx.fill(mound, with: .color(.white))
            ctx.stroke(mound, with: .color(Color(white: 0.75)), lineWidth: 0.5 * u)
            for (dx, dy) in [(-3.0, -5.0), (0.5, -6.0), (3.0, -4.5), (-1.0, -3.5)] {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + (dx - 0.6) * u, y: c.y + (dy - 0.9) * u, width: 1.2 * u, height: 1.8 * u)),
                         with: .color(Color(white: 0.82)))
            }
        }
        var b = Path()
        b.move(to: CGPoint(x: c.x - w / 2, y: c.y - h / 2))
        b.addLine(to: CGPoint(x: c.x + w / 2, y: c.y - h / 2))
        b.addQuadCurve(to: CGPoint(x: c.x + w / 2 - 3 * u, y: c.y + h / 2), control: CGPoint(x: c.x + w / 2, y: c.y + h / 2 - 1 * u))
        b.addLine(to: CGPoint(x: c.x - w / 2 + 3 * u, y: c.y + h / 2))
        b.addQuadCurve(to: CGPoint(x: c.x - w / 2, y: c.y - h / 2), control: CGPoint(x: c.x - w / 2, y: c.y + h / 2 - 1 * u))
        ctx.fill(b, with: .linearGradient(Gradient(colors: [Color(red: 0.98, green: 0.55, blue: 0.45), Color(red: 0.85, green: 0.38, blue: 0.32)]),
                                          startPoint: CGPoint(x: 0, y: c.y - h / 2), endPoint: CGPoint(x: 0, y: c.y + h / 2)))
        ctx.fill(Path(roundedRect: CGRect(x: c.x - w / 2, y: c.y - h / 2 - 0.6 * u, width: w, height: 1.6 * u), cornerRadius: 0.8 * u),
                 with: .color(Color(red: 1, green: 0.7, blue: 0.6)))
    }

    private static func poop(_ ctx: inout GraphicsContext, u: CGFloat) {
        let box = NurtureLayout.poopBox
        let c = CGPoint(x: box.width / 2 * u, y: box.height * 0.75 * u)
        let s = 0.8 * u
        let brown = Color(red: 0.55, green: 0.36, blue: 0.22), dark = Color(red: 0.42, green: 0.26, blue: 0.15)
        for t: (w: CGFloat, h: CGFloat, y: CGFloat) in [(11, 4.5, 0), (8, 4, -3.2), (5, 3.5, -6)] {
            let r = CGRect(x: c.x - t.w * s / 2, y: c.y + (t.y - t.h / 2) * s, width: t.w * s, height: t.h * s)
            ctx.fill(Path(roundedRect: r, cornerRadius: t.h * s / 2),
                     with: .linearGradient(Gradient(colors: [brown, dark]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        }
        var tip = Path()
        tip.move(to: CGPoint(x: c.x - 1.5 * s, y: c.y - 7.3 * s))
        tip.addQuadCurve(to: CGPoint(x: c.x + 1.2 * s, y: c.y - 9.8 * s), control: CGPoint(x: c.x + 1.5 * s, y: c.y - 7.5 * s))
        ctx.stroke(tip, with: .color(dark), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3 * s, y: c.y - 1.2 * s, width: 1.6 * s, height: 1 * s)), with: .color(.white.opacity(0.35)))
    }
}
