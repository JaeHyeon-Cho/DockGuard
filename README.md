# DockGuard

**English** | [한국어](README.ko.md)

A tiny macOS menu bar app that keeps the Dock pinned to one display on multi-monitor setups.

macOS moves the Dock to another display when you hold the pointer against the bottom edge of a display that doesn't have the Dock. DockGuard stops the pointer 1 pt above that edge on every display except the one you chose, so the Dock never moves. Passages between displays (parts of an edge where another display sits directly below) are left open.

## Features

- Choose which display keeps the Dock — remembered separately for each combination of connected displays (e.g. lid closed vs. lid open)
- Re-calculates automatically when displays are connected, disconnected or rearranged
- Recovers by itself after sleep and after permission changes
- Launch at login
- Toggle with the ⌃⌥⌘D shortcut (off by default, enable it in the menu)
- New version notice — **업데이트 확인…** (check for updates) in the menu, or an optional daily check (off by default). Opens the Releases page when a new version is out; never installs anything by itself
- Moves the Dock to the chosen display — with a button, or automatically on launch, target change and display changes (waits until you stop using the mouse; can be turned off)
- Stops watching the pointer entirely when the Dock is on the side or pinning is turned off
- Menu bar only (no Dock icon), no third-party dependencies

## Requirements

- macOS 15 or later (Intel and Apple Silicon)
- Guards the Dock when it's at the **bottom** of the screen. With the Dock on the left or right, macOS already keeps it on the outermost display, so DockGuard pauses itself.
- Works with Dock auto-hide.
- The menu is in Korean only for now.

## Install

### Download the app (recommended)

1. From the **Assets** of the [latest release](https://github.com/JaeHyeon-Cho/DockGuard/releases/latest), download `DockGuard-<version>.zip`. (`Source code` is the unbuilt source.)
2. Unzip it, move `DockGuard.app` to **Applications**, and open it.
3. If macOS says it can't verify the app, go to System Settings → Privacy & Security and click **Open Anyway** at the bottom. The app isn't notarized by Apple, so this is needed only the first time.

If **Open Anyway** doesn't appear, run this in Terminal and open the app again:

```bash
xattr -dr com.apple.quarantine /Applications/DockGuard.app
```

Release builds are always signed with the same certificate, so the Accessibility permission is kept when you replace the app with a newer version. (0.1 → 0.1.1 changed the signature, so the permission has to be granted once more.)

### Build from source

Requires Xcode 26 or later.

```bash
git clone https://github.com/JaeHyeon-Cho/DockGuard.git
cd DockGuard
xcodebuild -project DockGuard.xcodeproj -scheme DockGuard -configuration Release -derivedDataPath build/DerivedData build
ditto build/DerivedData/Build/Products/Release/DockGuard.app /Applications/DockGuard.app
open /Applications/DockGuard.app
```

You can also open `DockGuard.xcodeproj` in Xcode and build there.

#### Code signing (recommended)

By default the app is ad-hoc signed, so it builds without any certificate. However, an ad-hoc signature changes on every build, so **you'll have to grant the Accessibility permission again after each rebuild.** Signing with your own certificate keeps the permission.

1. In Xcode → Settings → Accounts, add your Apple Account and create an **Apple Development** certificate under Manage Certificates…. A free Apple ID (Personal Team) is enough.
2. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and fill in your team ID.

   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

`Config/Local.xcconfig` is git-ignored.

## First launch

1. Allow **Accessibility** access (System Settings → Privacy & Security → Accessibility). It's required to adjust the pointer position.
2. Menu bar icon → **Dock 둘 모니터** (display for the Dock) → pick a display.
3. If the Dock is on another display, DockGuard moves it over automatically. You can also use **Dock을 대상 모니터로 옮기기** (move the Dock to the chosen display) in the menu. The pointer briefly jumps there and back (under a second).
4. Optionally turn on **로그인 시 자동 실행** (launch at login).

A ⚠️ menu bar icon means the permission is missing. If the permission is on but nothing happens, remove DockGuard from the Accessibility list with − and add it again.

## Menu (Korean → English)

| Menu item | Meaning |
|---|---|
| Dock 고정 | Pin the Dock (on/off) |
| Dock 둘 모니터 | Display for the Dock |
| Dock을 대상 모니터로 옮기기 | Move the Dock to the chosen display |
| 대상이 바뀌면 Dock 자동으로 옮기기 | Move the Dock automatically when the target changes |
| 단축키 ⌃⌥⌘D로 Dock 고정 켜기/끄기 | Toggle pinning with ⌃⌥⌘D |
| 업데이트 확인… | Check for updates |
| 하루 한 번 자동으로 업데이트 확인 | Check for updates daily |
| 로그인 시 자동 실행 | Launch at login |
| 진단 정보 | Diagnostics (blocked edges, display list) |
| DockGuard 종료 | Quit DockGuard |

## Privacy

- The event tap receives only mouse **moves and drags**. It never sees keystrokes or clicks.
- The shortcut uses the system's global hotkey registration (`RegisterEventHotKey`), which only reports that the combination was pressed. Other keystrokes are never seen.
- The network is used **only to check for updates** — when you click **업데이트 확인…** or turn on the daily check, the app sends one request to the GitHub API (`api.github.com`) for the latest release. Nothing is sent besides a plain HTTP request with the app version in the User-Agent. If you do neither, the app never touches the network.
- Updates are never downloaded or installed by the app. It only opens this repository's Releases page in your browser.
- The only stored data is the on/off setting and the IDs of the chosen displays (`UserDefaults`).
- Release builds use the Hardened Runtime, so other processes can't inject code and borrow the Accessibility permission.

## Limitations

- On blocked displays the pointer can't reach the bottom 2 pt of the screen, and bottom hot corners on those displays won't trigger.
- A future macOS update could change when the Dock moves between displays. If that happens, try a larger margin (0–20 pt, default 1 pt, applied on next launch):

  ```bash
  defaults write local.dockguard.DockGuard edgeMargin -float 2
  ```

## Uninstall

1. In the menu, turn off **로그인 시 자동 실행** and click **DockGuard 종료**.
2. Move `DockGuard.app` from Applications to the Trash.
3. Remove DockGuard from System Settings → Privacy & Security → Accessibility with −.

## Project layout

| File | Role |
|---|---|
| `DockGuard/DockGuardApp.swift` | Menu bar UI |
| `DockGuard/AppState.swift` | Settings, display layout, permission and tap state |
| `DockGuard/CursorGuard.swift` | Event tap on a dedicated thread, pointer clamping, health checks |
| `DockGuard/DisplayLayout.swift` | Display list, blocked edges and target resolution (pure functions) |
| `DockGuard/DisplayWatcher.swift` | Display reconfiguration events |
| `DockGuard/Permissions.swift` | Accessibility permission |
| `DockGuard/LoginItem.swift` | Launch at login |
| `DockGuard/DockSettings.swift` | Reads the Dock position (bottom/left/right) |
| `DockGuard/DockMover.swift` | Finds which display has the Dock, moves the Dock |
| `DockGuard/HotKey.swift` | Global shortcut |
| `DockGuard/UpdateChecker.swift` | New version check (GitHub Releases) |
| `Config/` | Code signing settings (`Signing.xcconfig`, `Local.xcconfig.example`) |
| `DockGuardTests/` | Unit tests for edge calculation and target resolution |

Run the tests:

```bash
xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
```

View logs:

```bash
/usr/bin/log show --last 10m --predicate 'subsystem == "local.dockguard.DockGuard"' --style compact
```

Design notes and the roadmap are in [PLAN.md](PLAN.md) (Korean).

## License

[MIT](LICENSE)
