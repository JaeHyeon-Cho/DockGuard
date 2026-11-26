import Observation
import ServiceManagement

/// 로그인 시 자동 실행 (`SMAppService.mainApp`).
/// 설정의 원본은 시스템(시스템 설정 → 일반 → 로그인 항목)이므로 UserDefaults에 따로 저장하지 않고,
/// 사용자가 시스템 설정에서 바꿀 수도 있으니 주기적으로 refresh()한다.
@Observable
final class LoginItem {
    private(set) var status: SMAppService.Status = SMAppService.mainApp.status
    private(set) var lastError: String?

    var isEnabled: Bool { status == .enabled }
    /// 등록은 됐지만 시스템 설정에서 사용자가 허용해야 하는 상태
    var needsApproval: Bool { status == .requiresApproval }

    func setEnabled(_ enable: Bool) {
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            lastError = nil
            Log.app.notice("로그인 시 자동 실행 \(enable ? "켬" : "끔", privacy: .public)")
        } catch {
            lastError = error.localizedDescription
            Log.app.error("로그인 항목 \(enable ? "등록" : "해제", privacy: .public) 실패: \(error.localizedDescription, privacy: .public)")
        }
        refresh()
    }

    func refresh() {
        let now = SMAppService.mainApp.status
        if now != status { status = now }
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
