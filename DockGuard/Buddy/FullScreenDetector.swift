import AppKit
import CoreGraphics

/// 어떤 화면에서 다른 앱이 전체 화면으로 떠 있는지 알아낸다.
/// 전체 화면 창은 메뉴 막대 자리까지 화면을 꽉 채운다 (그냥 크게 키운 창은 메뉴 막대 아래부터).
nonisolated enum FullScreenDetector {
    struct Window: Sendable, Equatable {
        /// CG 전역 좌표 (왼쪽 위 원점)
        var bounds: CGRect
        var layer: Int
        var alpha: Double
        var pid: pid_t
    }

    /// 판단 (순수 함수): 보통 창 레벨(0)의, 보이는, 다른 앱 창 중에 화면을 꽉 채운 것이 있는지.
    static func isFullScreen(_ windows: [Window], on screen: CGRect, ownPID: pid_t, tolerance: CGFloat = 1) -> Bool {
        windows.contains { w in
            w.layer == 0 && w.alpha > 0 && w.pid != ownPID
                && abs(w.bounds.minX - screen.minX) <= tolerance && abs(w.bounds.minY - screen.minY) <= tolerance
                && abs(w.bounds.width - screen.width) <= tolerance && abs(w.bounds.height - screen.height) <= tolerance
        }
    }

    /// 지금 화면에 보이는 창들 (바탕화면 요소 빼고)
    static func currentWindows() -> [Window] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { w in
            guard let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict),
                  let layer = w[kCGWindowLayer as String] as? Int,
                  let pid = w[kCGWindowOwnerPID as String] as? pid_t
            else { return nil }
            return Window(bounds: bounds, layer: layer, alpha: w[kCGWindowAlpha as String] as? Double ?? 1, pid: pid)
        }
    }
}
