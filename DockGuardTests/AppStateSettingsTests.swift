import Foundation
import Testing
@testable import DockGuard

/// 설정 저장·읽기. 테스트마다 임시 UserDefaults 저장소를 쓰고 끝나면 지운다.
/// (테스트 호스트에서는 AppState가 권한 요청·이벤트 탭·단축키를 시작하지 않는다)
@MainActor
struct AppStateSettingsTests {
    private let suiteName = "local.dockguard.tests.\(UUID().uuidString)"
    private var defaults: UserDefaults { UserDefaults(suiteName: suiteName)! }

    private func cleanUp() {
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    @Test func 처음에는_기본값() {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        #expect(state.enabled)
        #expect(state.autoMoveDock)
        #expect(!state.hotKeyEnabled)
        #expect(!state.autoCheckUpdates)   // 기본은 네트워크를 쓰지 않음
        #expect(!state.buddyEnabled)       // Dock 친구는 기본 꺼짐
        #expect(state.buddySize == .medium)
        #expect(state.buddyOpacity == 1)
        #expect(state.buddyCorner == .right)
        #expect(state.edgeMargin == CursorGuard.defaultMargin)
    }

    @Test func 바꾼_설정은_다시_켜도_남음() {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        state.enabled = false
        state.autoMoveDock = false
        state.hotKeyEnabled = true
        state.autoCheckUpdates = true
        state.buddyEnabled = true
        state.buddySize = .large
        state.buddyOpacity = 0.5
        state.buddyCorner = .left

        let reopened = AppState(defaults: defaults)
        #expect(!reopened.enabled)
        #expect(!reopened.autoMoveDock)
        #expect(reopened.hotKeyEnabled)
        #expect(reopened.autoCheckUpdates)
        #expect(reopened.buddyEnabled)
        #expect(reopened.buddySize == .large)
        #expect(reopened.buddyOpacity == 0.5)
        #expect(reopened.buddyCorner == .left)
    }

    @Test(arguments: [
        (50.0, 20.0),   // 너무 크면 최대값
        (-3.0, 0.0),    // 음수면 0
        (2.5, 2.5),
    ])
    func 여백은_범위_안으로(stored: Double, expected: Double) {
        defer { cleanUp() }
        defaults.set(stored, forKey: "edgeMargin")
        #expect(AppState(defaults: defaults).edgeMargin == expected)
    }

    @Test func 언어_설정() {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        #expect(state.appLanguage == .system)
        #expect(!state.isRestartNeededForLanguage)

        state.appLanguage = .en
        #expect(defaults.stringArray(forKey: "AppleLanguages") == ["en"])   // macOS가 앱별 언어로 읽는 키
        #expect(state.isRestartNeededForLanguage)                           // 켤 때와 다르면 다시 시작 안내

        let reopened = AppState(defaults: defaults)
        #expect(reopened.appLanguage == .en)
        #expect(!reopened.isRestartNeededForLanguage)

        reopened.appLanguage = .system                                      // 시스템 설정 따름 → 앱 설정에서 키를 지움
        // (지우면 defaults.object는 시스템 전체 언어를 대신 돌려주므로, 앱 자체 설정에 남았는지를 본다)
        #expect(defaults.persistentDomain(forName: suiteName)?["AppleLanguages"] == nil)
    }

    @Test func 펫_종류_저장과_없는_펫() {
        defer { cleanUp() }
        #expect(AppState(defaults: defaults).buddyCharacterID == BuddyCharacters.defaultCharacter.id)

        let state = AppState(defaults: defaults)
        state.buddyCharacterID = BuddyCharacters.all.last!.id
        #expect(AppState(defaults: defaults).buddyCharacterID == BuddyCharacters.all.last!.id)

        // 지운 펫이나 더 새 버전에서 고른 펫이 저장돼 있으면 기본 펫으로
        defaults.set("dragon-from-the-future", forKey: "buddyCharacter")
        #expect(AppState(defaults: defaults).buddyCharacterID == BuddyCharacters.defaultCharacter.id)
    }
}
