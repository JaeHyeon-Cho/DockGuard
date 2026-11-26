import AppKit
import ApplicationServices

nonisolated enum Permissions {
    /// 손쉬운 사용 권한이 있는지 (안내창 없이 확인만)
    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    /// 권한이 없으면 시스템 안내창("손쉬운 사용 접근")을 띄운다.
    static func requestPrompt() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    @MainActor
    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// 권한 상태를 들고 있고, 바뀌면 알려 준다.
/// 권한은 앱 실행 중에도 시스템 설정에서 켜지거나 꺼질 수 있으므로 주기적으로 refresh()한다.
@Observable
final class PermissionMonitor {
    private(set) var isTrusted = Permissions.isTrusted()

    private static let promptedKey = "didPromptAccessibility"

    /// 처음 실행할 때 한 번만 시스템 안내창을 자동으로 띄운다. 이후에는 메뉴의 "권한 요청…"으로.
    func requestIfFirstLaunch() {
        guard !isTrusted, !UserDefaults.standard.bool(forKey: Self.promptedKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.promptedKey)
        Log.permission.notice("첫 실행: 권한 안내창 표시")
        Permissions.requestPrompt()
    }

    func request() {
        Permissions.requestPrompt()
    }

    /// 현재 권한을 다시 읽는다. 바뀌었으면 true.
    @discardableResult
    func refresh() -> Bool {
        let now = Permissions.isTrusted()
        guard now != isTrusted else { return false }
        isTrusted = now
        Log.permission.notice("손쉬운 사용 권한: \(now ? "허용됨" : "없음", privacy: .public)")
        return true
    }
}
