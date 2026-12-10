import AppKit

/// 펫을 오른쪽 클릭하면 뜨는 설정 메뉴 (PLAN.md 20).
/// 메뉴 막대 ▸ Dock 친구의 자주 쓰는 설정만 모았다. 바꾸면 메뉴 막대 쪽에도 그대로 보인다 (같은 `AppState` 값).
extension AppState {
    func buddyContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        if BuddyCharacters.isSelectable {
            menu.addItem(submenu(String(localized: "종류"), BuddyCharacters.all.map { c in
                ClosureMenuItem(c.name, checked: c.id == buddyCharacterID) { [weak self] in self?.buddyCharacterID = c.id }
            }))
        }
        menu.addItem(submenu(String(localized: "두드릴 것"), BuddyProps.all.map { p in
            ClosureMenuItem(p.name, checked: p.id == buddyPropID) { [weak self] in self?.buddyPropID = p.id }
        }))
        menu.addItem(submenu(String(localized: "크기"), BuddySize.allCases.map { size in
            ClosureMenuItem(size.label, checked: size == buddySize) { [weak self] in self?.buddySize = size }
        }))
        menu.addItem(.separator())

        menu.addItem(ClosureMenuItem(String(localized: "키우기 (밥·똥)"), checked: buddyNurture) { [weak self] in
            guard let self else { return }
            self.buddyNurture.toggle()
        })
        if buddyNurture, let n = nurtureStatus {
            let feed = ClosureMenuItem(String(localized: "밥 주기"), checked: false) { [weak self] in self?.feedBuddy() }
            feed.isEnabled = n.meals > 0
            menu.addItem(feed)
        }
        if hasCustomBuddyPosition {
            menu.addItem(ClosureMenuItem(String(localized: "Dock 친구 위치 초기화"), checked: false) { [weak self] in self?.resetBuddyPosition() })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(String(localized: "Dock 친구 숨기기"), checked: false) { [weak self] in self?.buddyEnabled = false })
        return menu
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu(title: title)
        items.forEach(sub.addItem)
        item.submenu = sub
        return item
    }
}

/// 누르면 클로저를 부르는 메뉴 항목. 동작은 `representedObject`에 붙여 메뉴 항목이 살아 있는 동안 남긴다.
@MainActor
func ClosureMenuItem(_ title: String, checked: Bool, handler: @escaping () -> Void) -> NSMenuItem {
    let action = MenuAction(handler)
    let item = NSMenuItem(title: title, action: #selector(MenuAction.run), keyEquivalent: "")
    item.target = action
    item.representedObject = action
    item.state = checked ? .on : .off
    return item
}

final class MenuAction: NSObject {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func run() { handler() }
}

extension NSMenuItem {
    /// 테스트에서 누른 것처럼 부른다
    func runAction() { (representedObject as? MenuAction)?.run() }
}
