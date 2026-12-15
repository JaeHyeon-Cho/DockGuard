# DockGuard

**English** | [한국어](README.ko.md)

[![Test](https://github.com/JaeHyeon-Cho/DockGuard/actions/workflows/test.yml/badge.svg)](https://github.com/JaeHyeon-Cho/DockGuard/actions/workflows/test.yml)

A tiny macOS menu bar app that keeps the Dock pinned to one display on multi-monitor setups.

macOS moves the Dock to another display when you hold the pointer against the bottom edge of a display that doesn't have the Dock. DockGuard stops the pointer 1 pt above that edge on every display except the one you chose, so the Dock never moves. Passages between displays (parts of an edge where another display sits directly below) are left open.

## Features

- Choose which display keeps the Dock — remembered separately for each combination of connected displays (e.g. lid closed vs. lid open)
- Re-calculates automatically when displays are connected, disconnected or rearranged
- Recovers by itself after sleep and after permission changes
- Launch at login
- Toggle with the ⌃⌥⌘D shortcut (off by default, enable it in the menu)
- Updates — **Check for Updates…** in the menu, or an optional daily check (off by default). When a new version is out, install and relaunch in one click (Sparkle, from 0.7)
- Moves the Dock to the chosen display — with a button, or automatically on launch, target change and display changes (waits until you stop using the mouse; can be turned off)
- Stops watching the pointer entirely when the Dock is on the side or pinning is turned off
- **Dock Buddy** (optional, off by default) — a little cat next to the Dock that types along with you (see below)
- Menu bar only (no Dock icon), no third-party dependencies

## Requirements

- macOS 15 or later (Intel and Apple Silicon)
- Guards the Dock when it's at the **bottom** of the screen. With the Dock on the left or right, macOS already keeps it on the outermost display, so DockGuard pauses itself.
- Works with Dock auto-hide.
- The menu is in English or Korean — follows the system language, or pick one in Settings.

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
2. Menu bar icon → **Display for the Dock** → pick a display.
3. If the Dock is on another display, DockGuard moves it over automatically. You can also use **Move the Dock to the Chosen Display** in the menu. The pointer briefly jumps there and back (under a second).
4. Optionally turn on **Settings → Launch at Login**.

The menu bar icon shows a 🔒 while the Dock is pinned; ⚠️ means the permission is missing. If the permission is on but nothing happens, remove DockGuard from the Accessibility list with − and add it again.

## Dock Buddy

An optional little cat that sits next to the Dock on a tiny keyboard and types along with you. Turn it on with **Show Dock Buddy** in the menu; it's off by default.

| When | What it does |
|---|---|
| Idle | Paws on the keyboard, breathing and blinking |
| You type | Taps the keys with alternating paws, keys light up, letters pop out |
| You type fast (5+ keys/s over 3 s) | Focused face, sweat drop, speed lines |
| You type really fast (9+ keys/s over 3 s) | Flames behind it 🔥 |
| No input for 5 minutes | Falls asleep on the keyboard |
| You click it | Jumps and says something in a speech bubble |

- Drag it anywhere; the spot is remembered for each combination of displays. **Reset Dock Buddy Position** puts it back next to the Dock.
- **Settings → Dock Buddy**: character (a cat, a capybara with a yuzu on its head 🍊, a scruffy pencil-sketch guinea pig ✏️, a puppy with black bangs and a party hat 🎉, a grumpy chihuahua with one folded ear 😤, a hand-drawn pencil chihuahua (Jungtaek ver.) ✏️, or a blue-pen chihuahua on graph paper (JH ver.) 🖊️), size, opacity, and which side of the Dock it sits on.
- **Settings → Dock Buddy → Tapping On**: what your buddy taps on — the mini keyboard, a pink keyboard with a heart 💗, piano keys 🎹, drums 🥁, a tatami mat (dust puffs up!), or a dinner table where the rice and side dishes bounce 🍚. Any buddy works with any of them.
- **Right-click your buddy** for quick settings: character, what it taps on, size, Raise It, Feed, and Hide.
- **Settings → Dock Buddy → Raise It (Food & Poop)** (off by default): typing earns food (one meal every 1,500 keystrokes). Click the bowl to feed your buddy and click poop to clean it up. Leave it hungry and it looks hungry and types weakly until you feed it. Hunger only drops while you're at the Mac.
- It pauses while the screen is locked or asleep and hides while another app is in full screen.
- Diagnostics shows your current and best typing speed.

### Key popping

Click the keys of the mini keyboard (or the piano keys, drums or tatami) to light them up one by one, like popping bubble wrap — your buddy taps along with the paw on that side. Light them all to get a little celebration. Lit spots go dark again after 30 seconds without a click.

### AI agent alerts

While you wait for an AI coding agent, the buddy can tell you when it's done, so you don't have to keep checking.

| Signal | What the buddy does |
|---|---|
| `dockguard://buddy/working` | Shows a thinking bubble (· · ·) while the agent works |
| `dockguard://buddy/done` | Hops and says **All done!** — the bubble stays until you type or click again |
| `dockguard://buddy/attention` | Hops and says **Needs your OK!** (e.g. a permission prompt) |

**Connect Claude Code in one click**: **Settings → Dock Buddy → AI Agent Alerts → Connect to Claude Code…**. DockGuard adds three hooks to `~/.claude/settings.json` and shows **✓ Connected to Claude Code** in the menu; **Disconnect from Claude Code…** removes them again.

- Only DockGuard's own hooks are added or removed. Your other settings and hooks stay exactly as they are — the text outside `hooks` isn't touched at all — and the file is backed up next to it (`settings.json.bak-dockguard-…`) before each change.
- If the file isn't valid JSON, DockGuard leaves it alone and tells you. A symlinked settings file (e.g. from dotfiles) is edited at its real location.
- It usually takes effect right away, even in Claude Code sessions that are already open.

Any program can send the signals with `open -g "dockguard://buddy/done"` (`-g` keeps your current app in front). To set Claude Code up by hand, use **Copy Hook Settings (Manual Setup)** and merge the copied `hooks` into `~/.claude/settings.json` (keep any hooks you already have):

```json
{
  "hooks": {
    "UserPromptSubmit": [
      { "hooks": [ { "type": "command", "command": "open -g \"dockguard://buddy/working\" >/dev/null 2>&1 || true", "async": true } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", "command": "open -g \"dockguard://buddy/done\" >/dev/null 2>&1 || true", "async": true } ] }
    ],
    "Notification": [
      { "matcher": "permission_prompt", "hooks": [ { "type": "command", "command": "open -g \"dockguard://buddy/attention\" >/dev/null 2>&1 || true", "async": true } ] }
    ]
  }
}
```

- `|| true` and the redirects keep Claude Code unaffected if DockGuard isn't installed, and `async` means Claude never waits for it.
- The permission alert arrives a few seconds after the prompt appears (that's when Claude Code sends it).
- With several agents at once, the latest signal wins. If no "done" comes, the thinking bubble goes away after 30 minutes.
- Signals are ignored while the Dock Buddy is off. Signals that arrive while the screen is locked are shown when you come back. If DockGuard isn't running, the signal starts it.
- Use the **Preview** items in the same menu to see each one.

## Menu

The menu follows the system language (English or Korean). You can also pick a language in **Settings → Language** (applied after a restart).

| Item | What it does |
|---|---|
| Pin the Dock | Turn guarding on/off. The menu bar icon shows a lock while the Dock is pinned |
| Show Dock Buddy | Turn the Dock Buddy on/off |
| Display for the Dock ▸ | Pick the display that keeps the Dock |
| Move the Dock to the Chosen Display | Bring the Dock over right now |
| Settings ▸ | Auto-move, ⌃⌥⌘D shortcut, launch at login, Dock Buddy (size, opacity, side, AI agent alerts), daily update check, language |
| Check for Updates… | Check GitHub for a newer version and offer to install it |
| Diagnostics ▸ | Version, pointer guard state, blocked edges, display list, where the Dock is |
| Quit DockGuard | |

## Privacy

- The Dock guard's event tap receives only mouse **moves and drags**. It never sees keystrokes or clicks.
- The Dock Buddy reacts to **how many** keys and clicks you press, never which keys. While the buddy is shown, a separate **listen-only** tap counts each key press so the paws land on time; it never reads the key code or character, cannot change or block input, and stops when the buddy is turned off. This uses the Input Monitoring permission (Accessibility, which the app already has, usually covers it; otherwise macOS asks once when you turn the buddy on). Without it the buddy falls back to macOS's running counters, which update only every 0.5 s. The letters it shows are made up.
- AI agent alerts accept only the three fixed addresses above; anything else in the address is ignored and never shown.
- The shortcut uses the system's global hotkey registration (`RegisterEventHotKey`), which only reports that the combination was pressed. Other keystrokes are never seen.
- The network is used **only for updates** — when you click **Check for Updates…** or turn on the daily check, the app fetches the version list (`appcast.xml`) attached to this repository's latest release on GitHub. No system information is sent. If you do neither, the app never touches the network.
- A new version is downloaded from GitHub only when you click **Install** in the update window, and installed only if its signature matches the developer's key ([Sparkle](https://sparkle-project.org)).
- The only stored data is the on/off setting and the IDs of the chosen displays (`UserDefaults`).
- Release builds use the Hardened Runtime, so other processes can't inject code and borrow the Accessibility permission.

## Limitations

- On blocked displays the pointer can't reach the bottom 2 pt of the screen, and bottom hot corners on those displays won't trigger.
- A future macOS update could change when the Dock moves between displays. If that happens, try a larger margin (0–20 pt, default 1 pt, applied on next launch):

  ```bash
  defaults write local.dockguard.DockGuard edgeMargin -float 2
  ```

## Uninstall

1. In the menu, turn off **Settings → Launch at Login** and click **Quit DockGuard**.
2. Move `DockGuard.app` from Applications to the Trash.
3. Remove DockGuard from System Settings → Privacy & Security → Accessibility with −.

## Project layout

| File | Role |
|---|---|
| `DockGuard/DockGuardApp.swift` | Menu bar UI |
| `DockGuard/MenuBarIcon.swift` | Menu bar icon (lock badge while pinned) |
| `DockGuard/Localizable.xcstrings` | Menu text (Korean source, English translation) |
| `DockGuard/Assets.xcassets` | App icon |
| `DockGuard/AppState.swift` | Settings, display layout, permission and tap state |
| `DockGuard/CursorGuard.swift` | Event tap on a dedicated thread, pointer clamping, health checks |
| `DockGuard/DisplayLayout.swift` | Display list, blocked edges and target resolution (pure functions) |
| `DockGuard/DisplayWatcher.swift` | Display reconfiguration events |
| `DockGuard/Permissions.swift` | Accessibility permission |
| `DockGuard/LoginItem.swift` | Launch at login |
| `DockGuard/DockSettings.swift` | Reads the Dock position (bottom/left/right) |
| `DockGuard/DockMover.swift` | Finds which display has the Dock, moves the Dock |
| `DockGuard/HotKey.swift` | Global shortcut |
| `DockGuard/AppUpdater.swift` | Updates (Sparkle; version list is `appcast.xml` on the latest release) |
| `DockGuard/Buddy/` | Dock Buddy: placement, window, mood and typing speed, input counts, drawing, full-screen detection |
| `Config/` | Code signing settings (`Signing.xcconfig`, `Local.xcconfig.example`), app icon drawing script (`icon/`) |
| `.github/workflows/test.yml` | CI: unit tests and a Release build on every push and pull request |
| `DockGuardTests/` | Unit tests (edges, target resolution, tap state, settings, update check, Dock Buddy) |

Run the tests:

```bash
xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
```

View logs:

```bash
/usr/bin/log show --last 10m --predicate 'subsystem == "local.dockguard.DockGuard"' --style compact
```

Design notes and the roadmap are in [PLAN.md](PLAN.md); versioning and release rules are in [docs/VERSIONING.md](docs/VERSIONING.md) (both in Korean).

## License

[MIT](LICENSE)
