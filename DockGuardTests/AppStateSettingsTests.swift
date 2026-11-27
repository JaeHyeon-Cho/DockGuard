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
        #expect(state.edgeMargin == CursorGuard.defaultMargin)
    }

    @Test func 바꾼_설정은_다시_켜도_남음() {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        state.enabled = false
        state.autoMoveDock = false
        state.hotKeyEnabled = true
        state.autoCheckUpdates = true

        let reopened = AppState(defaults: defaults)
        #expect(!reopened.enabled)
        #expect(!reopened.autoMoveDock)
        #expect(reopened.hotKeyEnabled)
        #expect(reopened.autoCheckUpdates)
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
}
