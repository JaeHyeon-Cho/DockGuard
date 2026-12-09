import CoreGraphics

/// Dock 친구를 둘 구석
nonisolated enum BuddyCorner: String, CaseIterable, Sendable {
    case right, left
}

/// Dock 친구 창의 자리를 계산한다 (순수 함수). 좌표는 모두 Cocoa 좌표(주 화면 왼쪽 아래 원점, 위로 갈수록 y 증가).
///
/// - Dock 막대 위치를 알면: 화면 바닥, Dock 막대 바로 옆. 옆에 자리가 없으면(Dock이 구석까지 닿음) Dock 위에 올라앉음.
/// - 모르면: 고른 구석. 아래에 Dock이 보이면 그 높이만큼 위, 아니면 바닥.
/// 어느 경우든 화면 밖으로 나가지 않게 맞춘다.
nonisolated enum BuddyPlacement {
    /// 화면 가장자리·Dock과 띄울 거리 (pt)
    static let margin: CGFloat = 8

    /// CG 전역 좌표(주 화면 왼쪽 위 원점) → Cocoa 좌표. `primaryHeight`는 주 화면(원점이 0,0인 화면)의 높이.
    static func cocoaRect(fromCG rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// - Parameters:
    ///   - screen: 친구를 둘 화면의 frame
    ///   - visible: 그 화면의 visibleFrame (Dock·메뉴 막대를 뺀 영역)
    ///   - dockBar: Dock 막대 위치 (Cocoa 좌표). 모르거나 다른 화면에 있으면 nil이어도 됨
    static func frame(
        screen: CGRect,
        visible: CGRect,
        dockBar: CGRect?,
        orientation: DockOrientation,
        corner: BuddyCorner,
        size: CGSize
    ) -> CGRect {
        var origin: CGPoint

        if orientation == .bottom, let bar = dockBar, bar.intersects(screen) {
            switch corner {
            case .right:
                let beside = bar.maxX + margin
                origin = beside + size.width <= screen.maxX - margin
                    ? CGPoint(x: beside, y: screen.minY)                          // 바닥, Dock 오른쪽
                    : CGPoint(x: bar.maxX - size.width - margin, y: bar.maxY)     // 자리 없음 → Dock 위 오른쪽 끝
            case .left:
                let beside = bar.minX - margin - size.width
                origin = beside >= screen.minX + margin
                    ? CGPoint(x: beside, y: screen.minY)
                    : CGPoint(x: bar.minX + margin, y: bar.maxY)
            }
        } else {
            let bottomInset = orientation == .bottom ? max(0, visible.minY - screen.minY) : 0
            var x = corner == .right ? screen.maxX - size.width - margin : screen.minX + margin
            // 옆에 놓인 Dock이 같은 쪽 구석에 있으면 그만큼 안쪽으로
            if orientation == .right, corner == .right { x -= max(0, screen.maxX - visible.maxX) }
            if orientation == .left, corner == .left { x += max(0, visible.minX - screen.minX) }
            origin = CGPoint(x: x, y: screen.minY + bottomInset)
        }

        // 화면 안으로
        origin.x = min(max(origin.x, screen.minX), screen.maxX - size.width)
        origin.y = min(max(origin.y, screen.minY), screen.maxY - size.height)
        return CGRect(origin: origin, size: size)
    }
}
