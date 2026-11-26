# DockGuard — 개발 계획

Dock이 다른 모니터로 넘어가지 않도록, 정해 둔 모니터에만 고정하는 개인용 메뉴 막대 앱.

## 0. 현재 환경 (2026-11-26 확인)

| 항목 | 값 |
|---|---|
| macOS | 27.2 |
| Xcode / Swift | 26.2 / 6.2.3 |
| 모니터 | 3대 — 내장 Retina(3456×2234, 주 모니터) + 5K 2대(5120×2880) |
| Dock 위치 | bottom |
| Dock 자동 숨김 | 꺼짐 |
| 디스플레이마다 별도 Spaces | 켜짐 (`spans-displays = 0`) → Dock이 모니터를 옮겨 다님 = 이 앱이 필요한 이유 |
| 아래쪽 핫 코너 | 왼쪽 아래 없음, 오른쪽 아래 꺼짐(`1`) |

### 모니터 배치 (CG 전역 좌표, 단위 pt)

| 모니터 | origin | 크기 | 범위 |
|---|---|---|---|
| 내장 (주) | (0, 0) | 1728×1117 | x 0~1728, y 0~1117 |
| 5K A | (-1376, -1440) | 2560×1440 | x -1376~1184, y -1440~0 |
| 5K B | (1184, -1440) | 2560×1440 | x 1184~3744, y -1440~0 |

→ **5K 두 대가 내장 모니터 위에 걸친 위아래 배치**. 대상이 내장일 때 막을 구간은
5K A 아래 변 x -1376~0, 5K B 아래 변 x 1728~3744 (x 0~1728은 내장으로 내려가는 통로라 막으면 안 됨).

목표: **개인용 앱** (앱스토어 출시 안 함 → 샌드박스 없음, 공증 없음). 소스는 공개하고, 쓰는 사람이 각자 빌드·서명한다 (README 참고).

## 1. 동작 원리

macOS는 커서가 *Dock이 없는 모니터의 아래쪽 끝*에 닿아 머무르면 Dock을 그 모니터로 옮긴다.
→ Dock이 없는 모니터에서는 커서가 아래쪽 끝 1~2px에 닿지 못하게 막는다.

- `CGEventTap`(session 레벨, `.defaultTap`)으로 `mouseMoved`, `left/right/otherMouseDragged` 이벤트를 받는다.
- 새 커서 위치가 "막아야 할 아래쪽 끝" 안에 들어오면 이벤트 위치를 `maxY - margin`으로 고치고 `CGWarpMouseCursorPosition`으로 커서도 맞춘다.
  - ⚠️ session 레벨 탭에서는 이벤트가 도착할 때 이미 커서가 움직인 상태일 수 있음 → 이벤트 위치만 고쳐서는 부족할 수 있으니 **가장 먼저 프로토타입으로 검증** (작업 순서 1단계).
  - ⚠️ 워프 뒤에는 기본 약 0.25초 동안 마우스 입력이 무시돼 커서가 끈적해짐 → `CGEventSource(stateID: .combinedSessionState)`의 `localEventsSuppressionInterval = 0` 설정, 또는 워프 직후 `CGAssociateMouseAndMouseCursorPosition(1)` 호출.
  - margin 기본값 **1pt** (좌표 단위는 픽셀이 아니라 pt).
- 탭이 시간 초과로 꺼지면(`tapDisabledByTimeout` / `ByUserInput`) 바로 다시 켠다.
- 탭은 **전용 스레드 + 자체 RunLoop**에서 돌린다 (메인 스레드에서 돌리면 SwiftUI 작업 때문에 시간 초과로 꺼질 수 있음).
- 잠자기에서 깨어나면(`NSWorkspace.didWakeNotification`) 탭이 살아 있는지 확인하고, 필요하면 다시 만든다.
- 권한: 이벤트를 **수정**하려면 손쉬운 사용(Accessibility) 권한 필요 → `AXIsProcessTrustedWithOptions`로 확인·요청.

### "막아야 할 아래쪽 끝" 계산
- 좌표는 CG 전역 좌표(왼쪽 위 원점, `CGDisplayBounds`) 하나로 통일. `NSScreen`(왼쪽 아래 원점)은 변환 후 사용.
- 각 모니터의 아래쪽 변 중에서 **바로 아래에 다른 모니터가 붙어 있지 않은 구간**만 막는다.
  (모니터가 위아래로 쌓여 있으면 그 경계는 다른 모니터로 넘어가는 통로이므로 막으면 안 됨.)
- Dock을 둘 모니터(대상 모니터)는 막지 않는다.
- 계산은 `[CGRect] + 대상 인덱스 → [막을 구간]` 형태의 **순수 함수**로 만든다 (단위 테스트하기 쉽게, 콜백에서는 결과 캐시만 사용).

### 예외 상황 처리
- **대상 모니터가 사라짐** (클램쉘, 케이블 분리): ~~막기를 멈추고 메뉴에 표시~~ → 모니터 조합마다 대상을 따로 기억하고, 처음 보는 조합이면 기본 대상 또는 주 모니터를 쓴다 (5장 6단계 참고).
- **앱을 켤 때 Dock이 다른 모니터에 있음**: 그대로 막으면 Dock이 있는 모니터의 아래쪽 끝이 막혀 Dock을 쓸 수 없음 → MVP에서는 메뉴에 "Dock을 대상 모니터로 옮기려면 대상 모니터 아래 끝에 커서를 대세요" 안내를 띄우고, 2차에서 자동 이동을 구현한다.

## 2. 기능 범위

### MVP (1차)
1. 메뉴 막대 아이콘만 있는 앱 (`LSUIElement`, Dock 아이콘 없음)
2. 메뉴: 켜기/끄기 · Dock 둘 모니터 선택(모니터 이름 목록) · 로그인 시 자동 실행 · 종료
3. 위 원리대로 커서 막기 (Dock 위치 = bottom 전제)
4. 모니터 연결/해제·배치 변경 시 경계 다시 계산 (`CGDisplayRegisterReconfigurationCallback`)
5. 설정 저장 (`UserDefaults`, 모니터는 `CGDisplayCreateUUIDFromDisplayID`의 UUID로 기억 → 재연결해도 유지)
6. 손쉬운 사용 권한이 없으면 메뉴에 안내 + 시스템 설정 열기 버튼
7. 대상 모니터가 없을 때 막기 중지 + 메뉴 표시, Dock 위치 안내 문구 (1장 "예외 상황 처리")
8. 잠자기에서 깨어난 뒤 이벤트 탭 확인·재생성

### 2차 (필요하면)
- 앱 시작 시 / 대상 모니터 변경 시 Dock을 대상 모니터로 옮기기 (커서를 대상 모니터 아래 끝으로 잠깐 보냈다 복귀)
- Dock 위치가 left/right일 때: 해당 쪽 변으로 같은 로직 적용 (`defaults read com.apple.dock orientation` 감시)
- Dock 자동 숨김일 때 동작 확인
- 화면 공유 중 Dock 숨기기 (DockLock Lite의 부가 기능 — 우선순위 낮음)
- 단축키로 켜기/끄기 토글

## 3. 기술 결정

| 항목 | 선택 | 이유 |
|---|---|---|
| UI | SwiftUI `MenuBarExtra` + AppKit 일부 | macOS 13+ 표준, 코드 적음 |
| 프로젝트 형태 | Xcode 프로젝트 (macOS App) | Info.plist·서명·로그인 항목 설정이 쉬움 |
| 자동 실행 | `SMAppService.mainApp.register()` | 현행 공식 API |
| 서명 | Apple Development 인증서(무료 계정 가능)로 **고정 서명** | ad-hoc 서명이면 빌드할 때마다 서명이 바뀌어 손쉬운 사용 권한을 다시 줘야 함. 팀 ID는 저장소에 올리지 않는 `Config/Local.xcconfig`에 적고, 없으면 ad-hoc으로 빌드됨 (`Config/Signing.xcconfig`) |
| 설치 위치 | `/Applications/DockGuard.app` | 로그인 항목·권한이 경로에 묶임 |
| 이벤트 탭 스레드 | 전용 `Thread` + `CFRunLoop` | 메인 스레드가 바빠도 탭이 꺼지지 않게 |
| 동시성 | 이벤트 탭 콜백·`CursorGuard`는 `nonisolated`, 캐시는 락으로 보호 | Xcode 26 새 프로젝트는 기본이 MainActor 격리 → C 콜백·`refcon` 처리에서 Swift 6 동시성 오류가 날 수 있음 |

## 4. 파일 구조

```
dock-guard/
├─ README.md / LICENSE / PLAN.md
├─ Config/
│  ├─ Signing.xcconfig        // 서명 기본값(ad-hoc) + Local.xcconfig 포함
│  └─ Local.xcconfig.example  // 복사해서 Local.xcconfig로 (팀 ID, 저장소에 안 올라감)
├─ DockGuard.xcodeproj
├─ DockGuard/
│  ├─ DockGuardApp.swift      // @main, MenuBarExtra, 메뉴 UI
│  ├─ AppState.swift          // 설정 저장(UserDefaults), 배치·권한·탭 상태 묶기
│  ├─ CursorGuard.swift       // CGEventTap(전용 스레드)·커서 막기·점검·재생성
│  ├─ DisplayLayout.swift     // 모니터 목록·이름·UUID, 막을 구간·대상 계산 (순수 함수)
│  ├─ DisplayWatcher.swift    // 모니터 연결·해제·배치 변경 감지
│  ├─ Permissions.swift       // 손쉬운 사용 권한 확인/요청
│  ├─ LoginItem.swift         // 로그인 시 자동 실행
│  └─ Log.swift               // os.Logger
└─ DockGuardTests/            // Swift Testing 단위 테스트
```
(Info.plist는 따로 두지 않고 빌드 설정에서 생성: `LSUIElement = YES`)

## 5. 작업 순서

1. **프로토타입으로 핵심 검증** (UI 없이): Xcode 프로젝트 생성 → 권한 요청 → 전용 스레드 이벤트 탭 + 위치 고정 + 워프(입력 무시 시간 0)를 하드코딩한 구간(5K A·B의 아래 변)에 적용해서
   - Dock이 실제로 안 넘어오는지
   - 커서가 끈적이거나 튀지 않는지
   확인. 안 되면 HID 레벨 탭 등 방식을 다시 정한다.
   - ✅ **2026-11-26 완료** — session 레벨 탭 + 위치 고정 + 워프(입력 무시 시간 0)로 Dock 이동이 막히고, 커서 이동도 자연스러움을 실사용으로 확인. Release 빌드 크기 152 KB. 코드는 `PrototypeGuard.swift` (4단계에서 `CursorGuard`로 정리).
2. `DisplayLayout`: 모니터 목록·이름·좌표, 막을 아래쪽 구간 계산(순수 함수) + 단위 테스트
   - **현재 실제 배치**(0장 표의 좌표)를 첫 테스트 케이스로
   - 가로 배치 · 높이가 다른 모니터 · 대상이 5K일 때(내장 아래 변 전체 막기)
   - ✅ **2026-11-26 완료** — `DisplayLayout.swift` + `DockGuardTests` (Swift Testing, 10개 통과). 실제 배치에서 계산한 구간이 1단계 하드코딩 값과 같음을 확인, 프로토타입은 이제 계산 결과(대상 = 주 모니터)를 사용. 테스트 실행: `xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData`
3. `Permissions`: 권한 확인·요청 흐름 정리
   - ✅ **2026-11-26 구현** — 첫 실행 때만 안내창 자동 표시, 이후엔 메뉴의 "권한 요청…". 0.5초마다 권한 재확인 → 실행 중 권한이 사라지면 탭을 바로 끄고, 돌아오면 다시 켬. 탭 생성 실패 시 메뉴에 "다시 시도". 재빌드·재설치 후에도 권한 유지됨(고정 서명) 확인.
   - ✅ 실행 중 권한 끄기/켜기 수동 확인 (끄면 ⚠️ + 막기 해제 + 마우스 정상, 켜면 자동 복귀)
   - 참고: 권한 화면 바로 열기 `open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"`
   - 로그: `NSLog` → `os.Logger` (`/usr/bin/log show --last 5m --predicate 'subsystem == "local.dockguard.DockGuard"'`)
4. `CursorGuard`: 프로토타입을 정리 — 계산된 구간 캐시 사용, 타임아웃 재활성화, 잠자기 후 재생성
   - ✅ **2026-11-26 구현** — `PrototypeGuard` → `CursorGuard.swift`. 0.5초마다 `healthCheck()`(꺼진 탭 다시 켜기, 무효가 된 탭은 다시 만들기) + 잠자기에서 깨어날 때 즉시 점검. 세대 번호로 옛 탭 스레드가 새 탭 상태를 덮어쓰지 않게 함. 메뉴에 탭 재활성화·재생성 횟수 표시.
   - ✅ 잠자기 → 깨어난 뒤에도 막기 동작 수동 확인
5. 메뉴 막대 UI + 연결: 켜기/끄기, 모니터 선택, 설정 저장, 대상 모니터 없음·Dock 위치 안내
   - ✅ **2026-11-26 구현** — `AppState.swift`로 상태·설정 분리 (`UserDefaults`: `enabled`, `targetDisplayUUID`, `targetDisplayName`). 첫 실행 시 대상 = 주 모니터. 같은 이름 모니터는 "(왼쪽)/(오른쪽)"으로 구분. 대상이 없으면 막기 멈춤 + 메뉴 경고, 메뉴 막대 아이콘 ⚠️. 디버그 표시는 "진단 정보" 하위 메뉴로. 테스트 14개 통과.
   - ✅ 메뉴에서 대상 바꾸기 · 앱 다시 켰을 때 설정 유지 수동 확인
6. 모니터 변경 감지 → 경계 재계산 (대상 모니터 사라짐/복귀 처리 포함)
   - ✅ **2026-11-26 구현** — `DisplayWatcher.swift` (`CGDisplayRegisterReconfigurationCallback`). 변경이 시작되면 막기를 바로 잠시 멈추고(옛 배치로 엉뚱한 곳을 막지 않게), 콜백이 0.5초 조용해지면 한 번만 다시 계산. 대상 모니터가 빠지면 5단계 처리대로 막기 멈춤 + 경고, 돌아오면 자동 복귀. init 중 설정 읽기가 didSet을 타서 배치를 두 번 계산하던 것도 고침.
   - 🔁 **클램쉘 실사용에서 바꿈** — 대상(내장)이 사라지면 막기를 멈추던 방식은 클램쉘로 외장 2대를 쓸 때 쓸모가 없어서, **연결된 모니터 조합마다 대상을 따로 기억**하도록 변경 (`targetsByConfiguration`: 조합 키 = 정렬한 UUID 목록).
     대상 결정 순서: ① 이 조합에서 메뉴로 고른 모니터 → ② 기본 대상(`targetDisplayUUID`, 처음 고른 모니터)이 연결돼 있으면 그것 → ③ 주 모니터.
     → 덮개 열림 = 내장, 클램쉘 = 주 모니터(V28UE)가 자동으로 대상. "대상 모니터 없음" 경고는 없앰. 테스트 19개 통과.
   - ✅ 클램쉘(외장 2대: TFG 왼쪽, V28UE 오른쪽·주 모니터)에서 대상 = V28UE, 막는 구간 = TFG 아래 변 전체 확인 (로그)
   - ✅ 클램쉘 ↔ 덮개 열기 전환 수동 확인 (클램쉘 = V28UE, 덮개 열면 내장으로 자동 복귀)
   - ⏳ 모니터 하나 뽑기/꽂기 · 배치 변경은 8단계 실사용 테스트에서 확인
7. 로그인 시 자동 실행
   - ✅ **2026-11-26 구현** — `LoginItem.swift` (`SMAppService.mainApp`). 상태의 원본은 시스템이라 UserDefaults에 저장하지 않고 2초마다 다시 읽음(시스템 설정에서 바꿔도 메뉴에 반영). 승인 필요(`requiresApproval`)면 메뉴에 안내 + 로그인 항목 설정 열기. 기본은 꺼짐 — 메뉴에서 직접 켬.
   - ✅ 메뉴에서 켜기 → 재로그인 후 자동 실행 + 권한 유지 + 바로 막기 동작 수동 확인
8. 실사용 테스트 (아래 체크리스트) → 2차 기능 검토

## 6. 테스트 체크리스트 (모니터 3대 환경)

- [x] 대상이 아닌 5K 모니터 2대 아래 끝에서 커서를 오래 대고 있어도 Dock이 안 넘어옴 (측정: 두 모니터 모두 y = -2에서 멈춤)
- [x] 대상 모니터에서는 Dock이 평소처럼 나타남
- [x] 5K → 내장으로 내려가는 통로(x 0~1728)에서 위아래 이동이 막히지 않음
- [x] 통로 끝(x = 0, 1728 근처)에서 대각선으로 움직여도 커서가 걸리지 않음
- [x] 막힌 구간에 닿을 때 커서가 끈적이거나 튀지 않음
- [ ] 모니터 사이 좌우 이동이 끊기지 않음 (경계 근처 아래쪽 모서리 포함)
- [x] 드래그 중(창 이동, 파일 드래그)에도 동일하게 동작
- [x] 기능 끄면 즉시 원래 동작
- [ ] 모니터 뽑았다 다시 꽂기 / 배치 변경 후에도 정상
- [x] 맥북 덮개 닫기(클램쉘) 시 외장 2대 조합의 대상(주 모니터)으로 막기, 다시 열면 내장으로 자동 복귀
- [x] 잠자기 후 깨어났을 때 이벤트 탭 살아 있음
- [ ] 전체 화면 앱에서 이상 없음
- [x] 재부팅 후 자동 실행 + 권한 유지

## 7. 위험 요소

- **macOS 업데이트**로 Dock 이동 조건(머무는 시간, 픽셀 범위)이 바뀔 수 있음 → margin 값을 설정으로 빼 두기
- 이벤트 탭이 느리면 커서가 끊겨 보임 → 콜백에서 계산 최소화 (경계 구간은 미리 계산해 캐시)
- 커서를 아래 끝 1pt에 못 대므로, 그 위치에 있는 UI는 다른 모니터에서 클릭 불가 (실사용상 거의 문제 없음)
- 막힌 모니터에서는 **아래쪽 핫 코너**가 동작하지 않음 (현재는 아래쪽 핫 코너를 안 써서 영향 없음)
- 이벤트 탭 방식 자체가 통하지 않을 가능성 → 작업 순서 1단계 프로토타입에서 먼저 확인

## 8. 전체 점검 (2026-11-26)

고친 것:
- ✅ **[보안] Release 빌드에 Hardened Runtime 켜고 `get-task-allow` 제거** (`ENABLE_HARDENED_RUNTIME = YES`, `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO`). 이전에는 같은 계정의 아무 프로세스나 코드를 주입해 손쉬운 사용 권한을 빌려 쓸 수 있었음. 고친 뒤 `flags=0x10000(runtime)`, 권한 없음, `DYLD_INSERT_LIBRARIES` 무시됨, 손쉬운 사용 권한 유지됨을 확인. Debug(테스트 호스트)는 그대로.
- ✅ **[버그] 탭 상태 경합** — 시작하는 순간 `stop()`이 겹치면 탭 없이 "동작 중"으로 남을 수 있었음. 상태·세대 번호·핸들을 잠금 하나(`control`)로만 바꾸고, 점검에서 "동작 중인데 탭 없음"도 죽은 것으로 처리.
- ✅ **[버그] 미러링된 모니터 제외** — 미러는 같은 좌표로 두 번 나와서 대상 모니터 아래 끝까지 막았음. (미러링 환경에서 실제 확인은 못 함)
- ✅ **[호환성] `CGAssociateMouseAndMouseCursorPosition(1)` 호출 제거** — 게임·원격 데스크톱·가상 머신이 일부러 끊어 둔 마우스-커서 연결을 되돌리지 않게.
  - ✅ 빼고도 막힌 구간에서 커서가 끈적이지 않음을 수동 확인 → 끈적임을 없애는 건 "입력 무시 시간 0" 설정(`localEventsSuppressionInterval = 0`)임

남은 것:
- ⚠️ 지금 쓰는 서명 인증서(Apple Development)가 **2027-01-08 만료**. 만료 뒤 설치된 앱이 계속 실행되는지·권한이 유지되는지 미확인. 갱신한 인증서로 다시 서명하면 이름(CN)이 같을 때 권한이 이어질 가능성이 높음.
- `DisplayWatcher`가 넘긴 자기 포인터를 해제하지 않음 (지금은 앱 수명과 같아 문제없음) → `deinit`에서 콜백 해제
- "Dock 고정"을 꺼도 이벤트 탭이 계속 돎 → 끌 때 탭도 멈추기
- 로그인 항목 상태는 메뉴를 열 때만 읽어도 됨 (지금 2초마다)
- 앱 크기 709 KB → arm64 전용 + dead strip으로 절반 이하 가능
- 탭 상태 전환·설정 저장은 단위 테스트 없음
- 최소 macOS는 실제로 15.0 (`Synchronization`의 `Mutex`/`Atomic` 사용). 3장의 "macOS 13+"는 UI 선택 근거일 뿐.

## 참고

- DockLock Lite (Mac App Store): https://apps.apple.com/app/docklock-lite/id6741814079
- DockLock Pro (GitHub): https://github.com/JulyIghor/DockLockPro
