import AppKit
import Sparkle

/// Sparkle로 새 버전을 확인하고, 받고, 설치한 뒤 다시 연다 (0.7부터, PLAN.md 16).
///
/// - 버전 목록(appcast)은 GitHub의 **최신 릴리스**에 첨부한 `appcast.xml` (`SUFeedURL`, Config/DockGuard-Info.plist).
/// - 내려받은 파일은 EdDSA 서명(`SUPublicEDKey`)이 맞을 때만 설치한다. 개인 키는 개발자 Mac의 키체인에만 있다.
/// - 자동 확인은 기본 꺼짐 (`SUEnableAutomaticChecks` = NO라서 Sparkle이 따로 묻지도 않음).
///   설정 ▸ "하루 한 번 자동으로 업데이트 확인"이 `automaticallyChecksForUpdates`를 켜고 끈다.
/// - 시스템 정보는 보내지 않는다 (Sparkle 기본값, `SUEnableSystemProfiling` 안 씀).
@MainActor
final class AppUpdater: NSObject, SPUStandardUserDriverDelegate {
    /// 지금 앱 버전 (`CFBundleShortVersionString`)
    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private var controller: SPUStandardUpdaterController!

    override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    /// 메뉴 "업데이트 확인…": 확인 → 새 버전 안내 → 설치하고 다시 열기
    func checkForUpdates() {
        NSApp.activate()   // 메뉴 막대 앱이라 창이 다른 앱 뒤에 뜨지 않게
        controller.checkForUpdates(nil)
    }

    var canCheckForUpdates: Bool { controller.updater.canCheckForUpdates }

    var automaticallyChecksForUpdates: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    // MARK: SPUStandardUserDriverDelegate
    // 메뉴 막대 앱(Dock 아이콘 없음): 자동 확인으로 새 버전을 찾으면 앞으로 가져와 보여 준다.

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        MainActor.assumeIsolated { NSApp.activate() }
    }
}
