import AppKit
import Testing
@testable import DockGuard

/// 펫 오른쪽 클릭 메뉴 (PLAN.md 20)
@MainActor
struct BuddyContextMenuTests {
    private let suiteName = "local.dockguard.tests.\(UUID().uuidString)"
    private var defaults: UserDefaults { UserDefaults(suiteName: suiteName)! }
    private func cleanUp() { UserDefaults().removePersistentDomain(forName: suiteName) }

    private func item(_ menu: NSMenu, _ title: String) -> NSMenuItem? { menu.items.first { $0.title == title } }

    @Test func 종류_물건_크기가_있고_지금_값에_체크() throws {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        let menu = state.buddyContextMenu()
        let kinds = try #require(item(menu, String(localized: "종류"))?.submenu)
        #expect(kinds.items.count == BuddyCharacters.all.count)
        #expect(kinds.items.filter { $0.state == .on }.map(\.title) == [BuddyCharacters.character(id: state.buddyCharacterID).name])
        let props = try #require(item(menu, String(localized: "두드릴 것"))?.submenu)
        #expect(props.items.map(\.title) == BuddyProps.all.map(\.name))
        #expect(props.items.filter { $0.state == .on }.count == 1)
        let sizes = try #require(item(menu, String(localized: "크기"))?.submenu)
        #expect(sizes.items.count == AppState.BuddySize.allCases.count)
        #expect(item(menu, String(localized: "Dock 친구 숨기기")) != nil)
    }

    @Test func 고르면_설정이_바뀌고_저장됨() throws {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        let menu = state.buddyContextMenu()
        let drum = try #require(item(menu, String(localized: "두드릴 것"))?.submenu?.items.first { $0.title == DrumProp().name })
        drum.runAction()
        #expect(state.buddyPropID == "drum")
        #expect(AppState(defaults: defaults).buddyPropID == "drum")

        let large = try #require(item(menu, String(localized: "크기"))?.submenu?.items.last)
        large.runAction()
        #expect(state.buddySize == .large)

        try #require(item(menu, String(localized: "키우기 (밥·똥)"))).runAction()
        #expect(state.buddyNurture)
    }

    @Test func 숨기기는_친구를_끔() throws {
        defer { cleanUp() }
        let state = AppState(defaults: defaults)
        state.buddyEnabled = true
        try #require(item(state.buddyContextMenu(), String(localized: "Dock 친구 숨기기"))).runAction()
        #expect(!state.buddyEnabled)
    }
}
