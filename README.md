# DockGuard

모니터를 여러 대 쓸 때 Dock이 다른 모니터로 넘어가지 않게, 정해 둔 모니터에만 고정해 주는 macOS 메뉴 막대 앱입니다.

macOS는 Dock이 없는 모니터의 아래쪽 끝에 커서를 대고 있으면 Dock을 그 모니터로 옮깁니다. DockGuard는 그런 모니터에서 커서가 아래쪽 끝에 닿지 못하게 1pt 위에서 멈춥니다. 모니터 사이를 오가는 통로(바로 아래에 다른 모니터가 붙어 있는 구간)는 막지 않습니다.

## 기능

- Dock을 둘 모니터 선택 — 연결된 모니터 조합마다 따로 기억합니다 (예: 노트북 덮개를 닫았을 때와 열었을 때)
- 모니터 연결·해제·배치 변경을 감지해서 자동으로 다시 계산
- 잠자기에서 깨어난 뒤, 권한이 바뀐 뒤에도 자동 복구
- 로그인 시 자동 실행
- 메뉴 막대 아이콘만 있는 작은 앱 (Dock 아이콘 없음, 외부 라이브러리 없음)

## 필요한 환경

- macOS 15 이상 (Intel, Apple Silicon)
- 빌드: Xcode 26 이상
- Dock 위치가 화면 **아래쪽**일 때만 동작합니다. 왼쪽·오른쪽 Dock은 아직 지원하지 않습니다.

## 빌드와 설치

```bash
git clone <이 저장소 주소>
cd dock-guard
xcodebuild -project DockGuard.xcodeproj -scheme DockGuard -configuration Release -derivedDataPath build/DerivedData build
ditto build/DerivedData/Build/Products/Release/DockGuard.app /Applications/DockGuard.app
open /Applications/DockGuard.app
```

Xcode에서 `DockGuard.xcodeproj`를 열어 빌드해도 됩니다.

### 서명 (권장)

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
3. Dock이 다른 모니터에 있으면, 고른 모니터의 아래쪽 끝에 커서를 잠깐 대서 옮깁니다.
4. 원하면 **로그인 시 자동 실행**을 켭니다.

메뉴 막대 아이콘이 ⚠️로 바뀌면 권한이 없다는 뜻입니다. 권한이 켜져 있는데도 동작하지 않으면, 손쉬운 사용 목록에서 DockGuard를 −로 지우고 다시 추가하세요.

## 개인정보

- 이벤트 탭은 마우스 **이동과 드래그**만 받습니다. 키보드 입력과 클릭은 보지 않습니다.
- 네트워크를 쓰지 않습니다.
- 저장하는 것은 켜기/끄기와 고른 모니터의 식별자뿐입니다 (`UserDefaults`).
- Release 빌드는 Hardened Runtime을 켜서, 다른 프로세스가 코드를 주입해 손쉬운 사용 권한을 빌려 쓰지 못하게 합니다.

## 알아 둘 점

- 막힌 모니터에서는 화면 맨 아래 2pt에 커서가 닿지 않습니다. 그 모니터의 아래쪽 핫 코너도 동작하지 않습니다.
- macOS 업데이트로 Dock이 넘어가는 조건이 바뀌면 동작하지 않을 수 있습니다.
- Apple 공증을 받지 않은 빌드를 다른 사람에게 건네면, 받은 쪽에서 처음 실행할 때 시스템 설정의 "그래도 열기"가 필요합니다.

## 구조

| 파일 | 역할 |
|---|---|
| `DockGuard/DockGuardApp.swift` | 메뉴 막대 UI |
| `DockGuard/AppState.swift` | 설정 저장, 모니터 배치·권한·탭 상태 묶기 |
| `DockGuard/CursorGuard.swift` | 이벤트 탭(전용 스레드), 커서 위치 고정, 탭 점검·재생성 |
| `DockGuard/DisplayLayout.swift` | 모니터 목록, 막을 구간 계산 (순수 함수) |
| `DockGuard/DisplayWatcher.swift` | 모니터 변경 감지 |
| `DockGuard/Permissions.swift` | 손쉬운 사용 권한 확인·요청 |
| `DockGuard/LoginItem.swift` | 로그인 시 자동 실행 |
| `DockGuardTests/` | 구간 계산·대상 결정 단위 테스트 |

테스트 실행:

```bash
xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
```

로그 보기:

```bash
/usr/bin/log show --last 10m --predicate 'subsystem == "local.dockguard.DockGuard"' --style compact
```

개발 과정과 남은 일은 [PLAN.md](PLAN.md)에 있습니다.

## 라이선스

[MIT](LICENSE)
