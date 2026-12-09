import SwiftUI

/// Dock 친구 그림. 지금은 도형으로 그린 원작 캐릭터 하나.
/// 그림을 바꿔 끼울 때는 이 파일만 바꾸면 된다 (PLAN.md 11.3).
struct BuddyArtwork: View {
    /// 숨쉬기 정도 (0~1). 몸이 살짝 커졌다 작아진다.
    var breath: CGFloat = 0

    private let body1 = Color(red: 0.98, green: 0.80, blue: 0.55)
    private let body2 = Color(red: 0.95, green: 0.66, blue: 0.40)
    private let ink = Color(red: 0.25, green: 0.18, blue: 0.14)
    private let blush = Color(red: 1.0, green: 0.55, blue: 0.55).opacity(0.55)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let bodyW = w * 0.82, bodyH = h * 0.62 * (1 + 0.03 * breath)
            let bodyRect = CGRect(x: (w - bodyW) / 2, y: h - bodyH - h * 0.04, width: bodyW, height: bodyH)

            ZStack {
                // 그림자
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: bodyW * 0.8, height: h * 0.07)
                    .position(x: w / 2, y: h - h * 0.035)

                // 귀
                ear(at: CGPoint(x: bodyRect.minX + bodyW * 0.22, y: bodyRect.minY + bodyH * 0.12), size: w * 0.22, tilt: -18)
                ear(at: CGPoint(x: bodyRect.maxX - bodyW * 0.22, y: bodyRect.minY + bodyH * 0.12), size: w * 0.22, tilt: 18)

                // 몸
                RoundedRectangle(cornerRadius: bodyH * 0.48, style: .continuous)
                    .fill(LinearGradient(colors: [body1, body2], startPoint: .top, endPoint: .bottom))
                    .frame(width: bodyW, height: bodyH)
                    .position(x: bodyRect.midX, y: bodyRect.midY)

                // 눈
                eye.position(x: bodyRect.midX - bodyW * 0.18, y: bodyRect.minY + bodyH * 0.45)
                eye.position(x: bodyRect.midX + bodyW * 0.18, y: bodyRect.minY + bodyH * 0.45)

                // 볼
                Ellipse().fill(blush).frame(width: w * 0.12, height: w * 0.07)
                    .position(x: bodyRect.midX - bodyW * 0.3, y: bodyRect.minY + bodyH * 0.6)
                Ellipse().fill(blush).frame(width: w * 0.12, height: w * 0.07)
                    .position(x: bodyRect.midX + bodyW * 0.3, y: bodyRect.minY + bodyH * 0.6)

                // 입
                Capsule().fill(ink).frame(width: w * 0.08, height: w * 0.035)
                    .position(x: bodyRect.midX, y: bodyRect.minY + bodyH * 0.6)
            }
        }
        .accessibilityLabel(Text("Dock 친구"))
    }

    private var eye: some View {
        Capsule().fill(ink).frame(width: 6, height: 9)
    }

    private func ear(at point: CGPoint, size: CGFloat, tilt: Double) -> some View {
        Triangle()
            .fill(body2)
            .frame(width: size, height: size)
            .rotationEffect(.degrees(tilt))
            .position(point)
    }
}

private nonisolated struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
