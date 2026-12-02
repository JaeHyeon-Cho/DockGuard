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
- 새 버전 알림 — 메뉴의 **업데이트 확인…**, 또는 하루 한 번 자동 확인(기본 꺼짐). 새 버전이 있으면 Releases 페이지를 열어 줌 (자동 설치는 하지 않음)
- Dock을 대상 모니터로 옮기기 — 버튼으로, 또는 앱 시작·대상 변경·모니터 변경 때 자동으로 (마우스를 쓰는 중이면 손을 뗄 때까지 기다림, 옵션으로 끌 수 있음)
- Dock이 화면 옆에 있거나 "Dock 고정"을 끄면 커서 감시를 멈춤 (마우스 이동을 아예 받지 않음)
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

## 개인정보

- 이벤트 탭은 마우스 **이동과 드래그**만 받습니다. 키보드 입력과 클릭은 보지 않습니다.
- 단축키는 시스템의 전역 단축키 등록(`RegisterEventHotKey`)을 써서, 그 조합이 눌렸다는 알림만 받습니다. 다른 키 입력은 보지 않습니다.
- 네트워크는 **업데이트를 확인할 때만** 씁니다 — 메뉴에서 **업데이트 확인…**을 누르거나 **하루 한 번 자동으로 업데이트 확인**을 켰을 때, GitHub API(`api.github.com`)에 최신 릴리스를 묻는 요청 하나를 보냅니다. 보내는 정보는 일반 HTTP 요청과 앱 버전(User-Agent)뿐입니다. 둘 다 안 하면 네트워크를 전혀 쓰지 않습니다.
- 업데이트를 내려받거나 설치하지 않습니다. 새 버전이 있으면 이 저장소의 Releases 페이지를 브라우저로 열기만 합니다.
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
| `DockGuard/UpdateChecker.swift` | 새 버전 확인 (GitHub Releases) |
| `Config/` | 서명 설정 (`Signing.xcconfig`, `Local.xcconfig.example`), 앱 아이콘 그리는 스크립트 (`icon/`) |
| `.github/workflows/test.yml` | CI: push·PR마다 단위 테스트와 Release 빌드 |
| `DockGuardTests/` | 단위 테스트 (막는 구간, 대상 결정, 탭 상태, 설정, 업데이트 확인) |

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
