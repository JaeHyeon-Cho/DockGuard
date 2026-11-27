import Foundation

/// Dock이 화면 어느 쪽에 있는지.
nonisolated enum DockOrientation: String, Sendable {
    case bottom, left, right

    /// macOS는 Dock이 아래에 있을 때만 모니터를 옮겨 다닌다.
    /// 옆(왼쪽·오른쪽)이면 맨 끝 모니터에 고정되므로 막을 필요가 없다. (PLAN.md 9.2 실험 1)
    var movesBetweenDisplays: Bool { self == .bottom }
}

/// 시스템 Dock 설정(`com.apple.dock`)을 읽는다.
nonisolated enum DockSettings {
    private static let domain = "com.apple.dock"

    /// 지금 Dock 위치. 값이 없거나 모르는 값이면 아래로 본다(기본값이 아래).
    static func orientation() -> DockOrientation {
        CFPreferencesAppSynchronize(domain as CFString)  // Dock 설정이 바뀌었을 수 있으니 캐시를 버리고 다시 읽는다
        return parseOrientation(CFPreferencesCopyAppValue("orientation" as CFString, domain as CFString))
    }

    static func parseOrientation(_ value: Any?) -> DockOrientation {
        guard let raw = value as? String else { return .bottom }
        return DockOrientation(rawValue: raw) ?? .bottom
    }
}
