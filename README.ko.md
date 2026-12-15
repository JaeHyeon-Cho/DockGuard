# DockGuard

[English](README.md) | **한국어**

[![Test](https://github.com/JaeHyeon-Cho/DockGuard/actions/workflows/test.yml/badge.svg)](https://github.com/JaeHyeon-Cho/DockGuard/actions/workflows/test.yml)

모니터를 여러 대 쓸 때 Dock이 다른 모니터로 넘어가지 않게, 정해 둔 모니터에만 고정해 주는 macOS 메뉴 막대 앱입니다.

macOS는 Dock이 없는 모니터의 아래쪽 끝에 커서를 대고 있으면 Dock을 그 모니터로 옮깁니다. DockGuard는 그런 모니터에서 커서가 아래쪽 끝에 닿지 못하게 1pt 위에서 멈춥니다. 모니터 사이를 오가는 통로(바로 아래에 다른 모니터가 붙어 있는 구간)는 막지 않습니다.

## 기능

- Dock을 둘 모니터 선택 — 연결된 모니터 조합마다 따로 기억합니다 (예: 노트북 덮개를 닫았을 때와 열었을 때)
- 모니터 연결·해제·배치 변경을 감지해서 자동으로 다시 계산
- 잠자기에서 깨어난 뒤, 권한이 바뀐 뒤에도 자동 복구
- 로그인 시 자동 실행
- 단축키 ⌃⌥⌘D로 켜기/끄기 (기본 꺼짐, 메뉴에서 켬)
- 업데이트 — 메뉴의 **업데이트 확인…**, 또는 하루 한 번 자동 확인(기본 꺼짐). 새 버전이 있으면 창에서 **설치하고 다시 열기**까지 한 번에 (Sparkle, 0.7부터)
- Dock을 대상 모니터로 옮기기 — 버튼으로, 또는 앱 시작·대상 변경·모니터 변경 때 자동으로 (마우스를 쓰는 중이면 손을 뗄 때까지 기다림, 옵션으로 끌 수 있음)
- Dock이 화면 옆에 있거나 "Dock 고정"을 끄면 커서 감시를 멈춤 (마우스 이동을 아예 받지 않음)
- **Dock 친구** (선택 기능, 기본 꺼짐) — Dock 옆에서 같이 타이핑하는 작은 고양이 (아래 참고)
- 메뉴 막대 아이콘만 있는 작은 앱 (Dock 아이콘 없음, 외부 라이브러리 없음)

## 필요한 환경

- macOS 15 이상 (Intel, Apple Silicon)
- Dock이 화면 **아래쪽**에 있을 때 막습니다. 왼쪽·오른쪽에 두면 macOS가 원래 Dock을 맨 끝 모니터에 고정하므로, DockGuard는 자동으로 쉽니다.
- Dock 자동 숨김을 켜도 동작합니다.
- 메뉴는 시스템 언어에 따라 한국어 또는 영어로 나옵니다. **설정 → 언어**에서 직접 고를 수도 있습니다 (다시 시작하면 적용).

## 설치

### 빌드된 앱 받기 (권장)

1. [Releases](https://github.com/JaeHyeon-Cho/DockGuard/releases/latest)의 **Assets**에서 `DockGuard-<버전>.zip`을 받습니다. (`Source code`는 빌드 전 소스입니다)
2. 압축을 풀고 `DockGuard.app`을 **응용 프로그램** 폴더로 옮긴 뒤 실행합니다.
3. "확인할 수 없음" 경고가 뜨면 시스템 설정 → 개인정보 보호 및 보안 → 맨 아래 **그래도 열기**를 누릅니다. Apple 공증을 받지 않은 앱이라 처음 한 번만 필요합니다.

[그래도 열기]가 안 보이면 터미널에서 아래 명령을 실행한 뒤 다시 엽니다.

```bash
xattr -dr com.apple.quarantine /Applications/DockGuard.app
```

배포 빌드는 같은 인증서로 계속 서명하므로, 새 버전을 덮어써도 손쉬운 사용 권한이 유지됩니다. (0.1 → 0.1.1은 서명이 바뀌어서 한 번 다시 줘야 합니다)

### 소스에서 빌드

Xcode 26 이상이 필요합니다.

```bash
git clone https://github.com/JaeHyeon-Cho/DockGuard.git
cd DockGuard
xcodebuild -project DockGuard.xcodeproj -scheme DockGuard -configuration Release -derivedDataPath build/DerivedData build
ditto build/DerivedData/Build/Products/Release/DockGuard.app /Applications/DockGuard.app
open /Applications/DockGuard.app
```

Xcode에서 `DockGuard.xcodeproj`를 열어 빌드해도 됩니다.

#### 서명 (권장)

기본값은 ad-hoc 서명이라 인증서 없이도 빌드됩니다. 다만 ad-hoc 서명은 빌드할 때마다 서명이 바뀌어서, **다시 빌드하면 손쉬운 사용 권한을 다시 줘야 합니다.** 자기 인증서로 서명하면 권한이 유지됩니다.

1. Xcode → Settings → Accounts에서 Apple Account를 추가하고, Manage Certificates…에서 **Apple Development** 인증서를 만듭니다. 무료 Apple ID(Personal Team)로 충분합니다.
2. `Config/Local.xcconfig.example`을 `Config/Local.xcconfig`로 복사하고 팀 ID를 적습니다.

   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

`Config/Local.xcconfig`는 저장소에 올라가지 않습니다.

## 처음 실행

1. **손쉬운 사용** 권한을 허용합니다 (시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용). 커서 위치를 고치려면 꼭 필요합니다.
2. 메뉴 막대 아이콘 → **Dock 둘 모니터**에서 모니터를 고릅니다.
3. Dock이 다른 모니터에 있으면 자동으로 옮겨집니다. 메뉴의 **Dock을 대상 모니터로 옮기기**로 직접 옮길 수도 있습니다. 옮기는 동안(1초 이내) 커서가 잠깐 움직였다 돌아옵니다.
4. 원하면 **설정 → 로그인 시 자동 실행**을 켭니다.

메뉴 막대 아이콘에 🔒가 보이면 Dock을 고정하고 있는 중이고, ⚠️로 바뀌면 권한이 없다는 뜻입니다. 권한이 켜져 있는데도 동작하지 않으면, 손쉬운 사용 목록에서 DockGuard를 −로 지우고 다시 추가하세요.

## Dock 친구

Dock 옆 미니 키보드 앞에 앉아서 같이 타이핑하는 작은 고양이예요. 메뉴의 **Dock 친구 보이기**로 켭니다 (기본 꺼짐).

| 언제 | 모습 |
|---|---|
| 대기 | 앞발을 키보드에 올리고 숨쉬기·깜빡임 |
| 타이핑할 때 | 왼발·오른발 번갈아 두드리고, 키에 불이 들어오고, 글자가 튐 |
| 빠르게 칠 때 (최근 3초 평균 초당 5타 이상) | 집중한 표정, 땀방울, 속도선 |
| 아주 빠르게 칠 때 (초당 9타 이상) | 등 뒤에 불꽃 🔥 |
| 5분 동안 입력이 없을 때 | 키보드에 엎드려 잠 |
| 클릭하면 | 폴짝 뛰며 말풍선으로 한마디 |

- 드래그로 아무 데나 옮길 수 있고, 모니터 조합마다 자리를 기억합니다. **Dock 친구 위치 초기화**로 Dock 옆으로 돌아갑니다.
- **설정 → Dock 친구**: 종류(고양이, 머리에 유자를 얹은 카피바라 🍊, 연필로 그린 복슬복슬한 기니피그 ✏️, 단발머리에 고깔모자를 쓴 강아지 🎉, 귀 한쪽이 접힌 사나운 치와와 😤, 연필 손그림 치와와(정택ver.) ✏️, 모눈 메모지에 파란 펜으로 그린 치와와(JHver.) 🖊️), 크기, 투명도, Dock 오른쪽·왼쪽.
- **설정 → Dock 친구 → 두드릴 것**: 미니 키보드, 하트가 박힌 핑크 키보드 💗, 피아노 건반 🎹, 드럼 🥁, 다다미(먼지가 폴삭!), 밥상(밥과 반찬이 들썩들썩 🍚) 중에서 골라요. 어떤 펫이든 어떤 물건이든 함께 쓸 수 있어요.
- **친구를 오른쪽 클릭**하면 종류, 두드릴 것, 크기, 키우기, 밥 주기, 숨기기를 바로 바꿀 수 있어요.
- **설정 → Dock 친구 → 키우기 (밥·똥)** (기본 꺼짐): 타이핑하면 밥이 쌓여요 (1,500타에 1개). 밥그릇을 눌러 먹이고, 똥은 눌러 치워 주세요. 굶기면 배고픈 얼굴로 힘없이 타이핑하다가 밥을 주면 돌아와요. 배는 Mac을 쓰는 동안에만 꺼져요.
- 화면이 잠기거나 꺼지면 쉬고, 다른 앱이 전체 화면이면 숨습니다.
- 진단 정보에서 지금 타이핑 빠르기와 최고 기록을 볼 수 있습니다.

### 키캡 톡톡

친구 앞 미니 키보드의 키(또는 피아노 건반·북·다다미)를 클릭하면 뽁뽁이처럼 하나씩 불이 켜지고, 친구가 그쪽 앞발로 같이 두드립니다. 다 켜면 작은 축하가 있어요. 30초 동안 안 누르면 켜진 자리가 다시 꺼집니다.

### AI 에이전트 알림

AI 코딩 에이전트를 기다리는 동안, 일이 끝나면 친구가 알려 줍니다. 화면을 계속 확인하지 않아도 돼요.

| 신호 | 친구가 하는 일 |
|---|---|
| `dockguard://buddy/working` | 에이전트가 일하는 동안 머리 옆에 생각 중 표시(· · ·) |
| `dockguard://buddy/done` | 콩콩 뛰며 **다 됐어요!** — 다시 입력하거나 클릭할 때까지 말풍선이 남아 있음 |
| `dockguard://buddy/attention` | 콩콩 뛰며 **확인해 주세요!** (권한 확인 등) |

**Claude Code는 클릭 한 번으로 연결**: **설정 → Dock 친구 → AI 에이전트 알림 → Claude Code에 연결하기…** 를 누르면 DockGuard가 `~/.claude/settings.json`에 훅 3개를 넣고, 메뉴에 **✓ Claude Code에 연결됨**이 보입니다. **Claude Code 연결 끊기…** 로 다시 뺄 수 있어요.

- DockGuard 훅만 넣고 뺍니다. 다른 설정과 훅은 그대로이고(`hooks` 밖의 글자는 아예 건드리지 않음), 바꾸기 전마다 같은 폴더에 백업합니다 (`settings.json.bak-dockguard-…`).
- 파일이 올바른 JSON이 아니면 건드리지 않고 알려 줍니다. 설정 파일이 심볼릭 링크(dotfiles 등)면 실제 파일을 고칩니다.
- 보통 이미 열려 있는 Claude Code에도 바로 적용됩니다.

어떤 프로그램이든 `open -g "dockguard://buddy/done"`으로 신호를 보낼 수 있습니다 (`-g`는 지금 쓰는 앱을 앞에 그대로 둠). Claude Code에 직접 넣고 싶으면 **훅 설정 복사 (직접 넣기)** 를 누른 뒤, 복사된 `hooks`를 `~/.claude/settings.json`에 합쳐 넣으세요 (이미 있는 훅은 그대로 둡니다).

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

- `|| true`와 출력 버리기 덕분에 DockGuard가 없어도 Claude Code에는 영향이 없고, `async`라서 Claude가 기다리지 않습니다.
- 권한 확인 알림은 확인 창이 뜨고 몇 초 뒤에 옵니다 (Claude Code가 그때 보냄).
- 에이전트 여러 개를 함께 돌리면 마지막 신호를 따릅니다. 끝 신호가 오지 않으면 생각 중 표시는 30분 뒤 사라집니다.
- Dock 친구가 꺼져 있으면 신호를 무시합니다. 화면이 잠긴 동안 온 신호는 돌아왔을 때 보여 줍니다. DockGuard가 꺼져 있으면 신호가 DockGuard를 실행합니다.
- 같은 메뉴의 **미리 보기**로 하나씩 볼 수 있습니다.

## 개인정보

- Dock을 지키는 이벤트 탭은 마우스 **이동과 드래그**만 받습니다. 키보드 입력과 클릭은 보지 않습니다.
- Dock 친구는 키보드·마우스를 **몇 번** 눌렀는지만 보고, 어떤 키를 눌렀는지는 보지 않습니다. 친구가 보이는 동안에는 앞발을 키 누른 순간에 맞추려고 따로 **듣기 전용** 탭이 키를 누를 때마다 숫자 하나만 올립니다. 키 코드나 글자는 읽지 않고, 입력을 바꾸거나 막지 못하며, 친구를 끄면 같이 꺼집니다. 이 탭은 입력 모니터링 권한을 씁니다 (이미 준 손쉬운 사용 권한으로 대개 충분하고, 아니면 친구를 켤 때 macOS가 한 번 묻습니다). 권한이 없으면 macOS가 세는 누적 횟수로 보는데, 이건 0.5초마다 묶여서 올라가 앞발이 조금 덜 맞습니다. 튀는 글자는 정해 둔 글자입니다.
- AI 에이전트 알림은 위의 정해 둔 주소 세 가지만 받고, 주소에 든 다른 글자는 무시하며 화면에 띄우지 않습니다.
- 단축키는 시스템의 전역 단축키 등록(`RegisterEventHotKey`)을 써서, 그 조합이 눌렸다는 알림만 받습니다. 다른 키 입력은 보지 않습니다.
- 네트워크는 **업데이트에만** 씁니다 — 메뉴에서 **업데이트 확인…**을 누르거나 **하루 한 번 자동으로 업데이트 확인**을 켰을 때, 이 저장소 최신 릴리스의 버전 목록(`appcast.xml`)을 GitHub에서 받습니다. 시스템 정보는 보내지 않습니다. 둘 다 안 하면 네트워크를 전혀 쓰지 않습니다.
- 새 버전은 사용자가 창에서 **설치**를 눌렀을 때만 GitHub에서 내려받고, 개발자 키로 서명이 맞는지 확인한 뒤에만 설치합니다 ([Sparkle](https://sparkle-project.org)).
- 저장하는 것은 켜기/끄기와 고른 모니터의 식별자뿐입니다 (`UserDefaults`).
- Release 빌드는 Hardened Runtime을 켜서, 다른 프로세스가 코드를 주입해 손쉬운 사용 권한을 빌려 쓰지 못하게 합니다.

## 알아 둘 점

- 막힌 모니터에서는 화면 맨 아래 2pt에 커서가 닿지 않습니다. 그 모니터의 아래쪽 핫 코너도 동작하지 않습니다.
- macOS 업데이트로 Dock이 넘어가는 조건이 바뀌면 동작하지 않을 수 있습니다. 그럴 때는 막는 여백을 늘려 볼 수 있습니다 (0~20pt, 기본 1pt, 앱을 다시 켜면 적용).

  ```bash
  defaults write local.dockguard.DockGuard edgeMargin -float 2
  ```

## 지우기

1. 메뉴에서 **설정 → 로그인 시 자동 실행**을 끄고 **DockGuard 종료**를 누릅니다.
2. 응용 프로그램 폴더에서 `DockGuard.app`을 휴지통에 넣습니다.
3. 시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용에서 DockGuard를 −로 지웁니다.

## 구조

| 파일 | 역할 |
|---|---|
| `DockGuard/DockGuardApp.swift` | 메뉴 막대 UI |
| `DockGuard/MenuBarIcon.swift` | 메뉴 막대 아이콘 (고정 중 자물쇠) |
| `DockGuard/Localizable.xcstrings` | 메뉴 문구 (한국어 원문, 영어 번역) |
| `DockGuard/Assets.xcassets` | 앱 아이콘 |
| `DockGuard/AppState.swift` | 설정 저장, 모니터 배치·권한·탭 상태 묶기 |
| `DockGuard/CursorGuard.swift` | 이벤트 탭(전용 스레드), 커서 위치 고정, 탭 점검·재생성 |
| `DockGuard/DisplayLayout.swift` | 모니터 목록, 막을 구간·대상 계산 (순수 함수) |
| `DockGuard/DisplayWatcher.swift` | 모니터 변경 감지 |
| `DockGuard/Permissions.swift` | 손쉬운 사용 권한 확인·요청 |
| `DockGuard/LoginItem.swift` | 로그인 시 자동 실행 |
| `DockGuard/DockSettings.swift` | Dock 위치(아래·왼쪽·오른쪽) 읽기 |
| `DockGuard/DockMover.swift` | Dock이 있는 모니터 찾기, Dock 옮기기 |
| `DockGuard/HotKey.swift` | 전역 단축키 |
| `DockGuard/AppUpdater.swift` | 업데이트 (Sparkle, 버전 목록은 최신 릴리스의 `appcast.xml`) |
| `DockGuard/Buddy/` | Dock 친구: 자리 계산, 창, 기분·타이핑 세기, 입력 횟수, 그림, 전체 화면 감지 |
| `Config/` | 서명 설정 (`Signing.xcconfig`, `Local.xcconfig.example`), 앱 아이콘 그리는 스크립트 (`icon/`) |
| `.github/workflows/test.yml` | CI: push·PR마다 단위 테스트와 Release 빌드 |
| `DockGuardTests/` | 단위 테스트 (막는 구간, 대상 결정, 탭 상태, 설정, Dock 친구, Claude Code 훅) |

테스트 실행:

```bash
xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
```

로그 보기:

```bash
/usr/bin/log show --last 10m --predicate 'subsystem == "local.dockguard.DockGuard"' --style compact
```

개발 과정과 남은 일은 [PLAN.md](PLAN.md)에, 버전 관리·배포 규칙은 [docs/VERSIONING.md](docs/VERSIONING.md)에 있습니다.

## 라이선스

[MIT](LICENSE)
