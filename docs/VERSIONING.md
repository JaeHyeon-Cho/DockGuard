# 버전 관리 · 배포 규칙

DockGuard의 버전 번호, Git 태그, GitHub Release, 서명을 어떻게 맞추는지 정한 규칙입니다.
배포할 때는 맨 아래 **배포 순서**를 그대로 따릅니다.

## 1. 버전 번호

앱에는 번호가 두 개 있습니다. 둘 다 `DockGuard.xcodeproj/project.pbxproj`에 있습니다.

| 빌드 설정 | Info.plist 키 | 형식 | 예 | 용도 |
|---|---|---|---|---|
| `MARKETING_VERSION` | `CFBundleShortVersionString` | `주.부` 또는 `주.부.수` (숫자와 점만) | `0.3`, `0.2.1` | 사용자에게 보이는 버전. 태그·Release·업데이트 알림이 이 값을 씀 |
| `CURRENT_PROJECT_VERSION` | `CFBundleVersion` | 정수 | `4` | 빌드 번호. 배포할 때마다 1씩 늘림 |

### 어떤 자리를 올리나 (1.0 전까지)

| 바뀐 것 | 올리는 자리 | 예 |
|---|---|---|
| 새 기능, 메뉴·설정 추가나 변경, 동작 방식 변경 | 부 (`0.2` → `0.3`) | 2차 기능 모음, 3차 메뉴 정리 |
| 버그 수정, 서명·빌드만 바뀜, 문서만 바뀜 | 수 (`0.2` → `0.2.1`) | 0.1 → 0.1.1 (서명만 바뀜) |
| 사용자에게 보이는 변화가 없음 (테스트, CI, 리팩터링만) | 올리지 않음 | — |

- 1.0은 지인 외 사용자에게 널리 배포할 준비(공증 등)가 됐을 때 따로 정합니다.
- **숫자와 점만 씁니다.** `0.3-beta`, `0.3rc1` 같은 꼬리는 쓰지 않습니다. 0.6까지의 업데이트 확인(`UpdateChecker.isNewer`)은 숫자가 아닌 버전을 "알 수 없음"으로 처리해서 알림이 뜨지 않습니다.
- 0.7부터는 Sparkle이 **빌드 번호**(`CFBundleVersion` = appcast의 `sparkle:version`)로 새 버전인지 판단합니다. 그래서 빌드 번호를 꼭 늘려야 합니다.
- 끝의 0은 같은 버전으로 봅니다 (`0.2` == `0.2.0`). 그러니 `0.2.0`처럼 쓰지 말고 `0.2`로 씁니다.

### 빌드 번호

- 배포할 때마다 **1씩 늘립니다.** 부·수 버전을 올릴 때도 늘립니다.
- 절대 줄이거나 같은 번호를 다시 쓰지 않습니다.

### 바꾸는 곳 (4곳을 모두 같이)

앱 타깃과 테스트 타깃의 Debug·Release, 모두 4곳에 같은 값이 있어야 합니다.

```bash
# 예: 0.2(빌드 3) → 0.3(빌드 4)
sed -i '' 's/MARKETING_VERSION = 0.2;/MARKETING_VERSION = 0.3;/g; s/CURRENT_PROJECT_VERSION = 3;/CURRENT_PROJECT_VERSION = 4;/g' DockGuard.xcodeproj/project.pbxproj
grep -c "MARKETING_VERSION = 0.3;" DockGuard.xcodeproj/project.pbxproj        # 4여야 함
grep -c "CURRENT_PROJECT_VERSION = 4;" DockGuard.xcodeproj/project.pbxproj    # 4여야 함
```

## 2. 브랜치 · 태그

- `main`: 배포된 코드만. 태그는 여기에만 붙습니다.
- `develop`: 다음 버전 개발 (0.4부터). 작업은 `develop`에서 하거나, 큰 작업은 `develop`에서 브랜치를 따서 PR로 `develop`에 합칩니다.
- 배포할 때 `develop` → `main` PR을 만들어 합칩니다. `main`·`develop`에 push할 때와 PR마다 CI(`.github/workflows/test.yml`)가 테스트와 Release 빌드를 돌립니다.
- 0.3까지는 `phase2`·`phase3` 같은 단계별 브랜치에서 바로 `main`으로 PR을 보냈습니다.
- **버전은 배포하기로 한 PR 안에서 올립니다.** 버전을 올리는 커밋은 따로 만들고(메시지는 버전 번호만, 예: `0.3`), CI를 거친 뒤 합칩니다. 그래서 `main`은 합친 순간 이미 새 버전입니다.
- 태그는 `v` + `MARKETING_VERSION` (`v0.3`). 버전을 올린 커밋이 들어간 `main`의 커밋에 붙입니다.
- 태그는 한 번 공개하면 옮기거나 지우지 않습니다. 잘못 배포했으면 수 버전을 올려 다시 배포합니다.

## 3. GitHub Release

| 항목 | 규칙 |
|---|---|
| 태그 | `vX.Y` (위 규칙) |
| 제목 | `DockGuard X.Y` |
| 첨부 | `DockGuard-X.Y.zip` (`DockGuard.app` + `설치 안내.txt`), `DockGuard-X.Y.zip.sha256`, **`DockGuard-X.Y-update.zip`·`appcast.xml`** (Sparkle 업데이트용, 0.7부터) |
| 설명 | 새 기능·개선, 설치, **업데이트하는 경우**(권한이 유지되는지), 개인정보, SHA-256 |
| 상태 | 정식 배포는 초안·사전 출시로 두지 않음. 앱의 업데이트 확인은 **최신(latest) 릴리스**만 봄: 0.6까지는 `releases/latest` API, 0.7부터는 `releases/latest/download/appcast.xml`. 초안·사전 출시는 잡히지 않음 |

- 설명은 Markdown 원문을 붙여 넣습니다. 렌더링된 화면을 복사해 붙이면 HTML로 들어가 강조 상자 등이 깨집니다. (`gh release create --notes-file`을 쓰면 안전)
- `Source code` 압축 파일은 GitHub가 자동으로 붙이며 지울 수 없습니다. 설명 맨 위에 "Assets에서 zip을 받으라"는 안내를 둡니다.

## 4. 서명

- 배포 빌드는 **항상 같은 개인 인증서(Apple Development, Personal Team)** 로 서명합니다. 팀 ID는 저장소에 올리지 않는 `Config/Local.xcconfig`에 있습니다.
- 서명 주체가 같아야 사용자가 새 버전을 덮어써도 손쉬운 사용 권한이 유지됩니다. 인증서를 바꾸는 버전에서는 릴리스 설명에 "권한을 한 번 다시 줘야 한다"고 적습니다.
- 지금 인증서 만료: **2027-11-27**. 그 전에 갱신하고, 갱신 후 첫 배포에서 권한이 이어지는지 확인합니다.
- Release 빌드는 Hardened Runtime이 켜져 있고 디버그용 권한(`get-task-allow`)이 없어야 합니다.

### Sparkle 서명 키 (0.7부터)

- 업데이트 파일은 EdDSA 키로 서명합니다. **개인 키는 이 Mac의 로그인 키체인에만** 있고(`generate_keys`가 만듦), 공개 키는 `Config/DockGuard-Info.plist`의 `SUPublicEDKey`에 있습니다.
- 개인 키는 저장소·dist·채팅 어디에도 올리지 않습니다.
- **키를 잃으면 이미 배포한 앱에 더는 업데이트를 보낼 수 없습니다** (공개 키가 앱에 박혀 있음). 안전한 곳에 따로 백업해 두세요:
  `build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x <저장할 파일>` (다른 Mac에서는 `-f <파일>`로 가져오기)
- 공개 키를 바꾸면, 바꾼 버전은 사용자가 한 번 직접 내려받아 덮어써야 합니다.

## 5. 배포 순서

배포하기로 한 PR(`develop` → `main`)에서:

1. 버전 올리기 (1장의 "바꾸는 곳"), 커밋 메시지는 버전 번호만
2. `PLAN.md`에 배포 기록 한 줄
3. push → CI 통과 확인 → `main`에 합치기

`main`에서:

4. 테스트와 Release 빌드
   ```bash
   rm -rf build/DerivedData
   xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
   xcodebuild -project DockGuard.xcodeproj -scheme DockGuard -configuration Release -derivedDataPath build/DerivedData build
   ```
5. 빌드 결과 확인 — 아래가 모두 맞아야 함
   ```bash
   B=build/DerivedData/Build/Products/Release/DockGuard.app
   codesign --verify --strict --deep "$B"
   codesign -dv --entitlements - "$B" 2>&1 | grep -E "flags|TeamIdentifier|get-task"   # runtime, 개인 팀, get-task 없음
   plutil -extract CFBundleShortVersionString raw "$B/Contents/Info.plist"            # 새 버전
   lipo -archs "$B/Contents/MacOS/DockGuard"                                         # x86_64 arm64
   ```
6. 이 Mac에 덮어써서 설치하고, 권한이 유지되는지 확인 (로그에 "손쉬운 사용 권한: 허용됨")
7. `dist/`에 zip·체크섬·릴리스 설명 만들기 (`dist/`는 git에 올라가지 않음)
   ```bash
   mkdir -p dist/DockGuard && ditto "$B" dist/DockGuard/DockGuard.app   # + 설치 안내.txt
   xattr -cr dist/DockGuard
   ditto -c -k --norsrc --keepParent dist/DockGuard dist/DockGuard-X.Y.zip
   (cd dist && shasum -a 256 DockGuard-X.Y.zip > DockGuard-X.Y.zip.sha256)
   ```
   Sparkle 업데이트용 zip과 `appcast.xml` (업데이트 창에 보일 짧은 설명을 HTML로 써서 넘김, 키체인 접근을 물으면 허용):
   ```bash
   scripts/make-appcast.sh "$B" dist/update-notes-X.Y.html   # → dist/DockGuard-X.Y-update.zip, dist/appcast.xml
   ```
8. 태그와 Release 만들기
   ```bash
   gh release create vX.Y dist/DockGuard-X.Y.zip dist/DockGuard-X.Y.zip.sha256 \
     dist/DockGuard-X.Y-update.zip dist/appcast.xml \
     --target main --title "DockGuard X.Y" --notes-file dist/RELEASE_NOTES-X.Y.md --latest
   ```
9. 확인
   - 올라간 zip을 내려받아 SHA-256이 같은지
   - 태그가 `main`의 버전 커밋을 가리키는지
   - `https://api.github.com/repos/JaeHyeon-Cho/DockGuard/releases/latest`의 `tag_name`이 새 버전인지 (0.6까지의 앱이 업데이트 알림을 받는지)
   - `https://github.com/JaeHyeon-Cho/DockGuard/releases/latest/download/appcast.xml`이 새 버전(빌드 번호)을 가리키는지 (0.7부터의 앱이 Sparkle로 업데이트하는지)

## 6. 지금까지

| 버전 | 빌드 | 태그 | 서명 | 내용 |
|---|---|---|---|---|
| 0.1 | 1 | (없음) | 회사 팀 인증서 | 1차(MVP). zip으로만 배포 |
| 0.1.1 | 2 | `v0.1.1` | 개인 인증서로 전환 | 기능은 0.1과 같음. 0.1에서 오면 권한 다시 |
| 0.2 | 3 | `v0.2` | 개인 | 2차: Dock 옮기기, 옆 Dock, 단축키, 업데이트 확인 |
| 0.3 | 4 | `v0.3` | 개인 | 3차: 메뉴 정리, 자물쇠 아이콘, 영어 메뉴·언어 선택, 앱 아이콘, CI |
| 0.4 | 5 | `v0.4` | 개인 | 4차: Dock 친구(선택 기능, 기본 꺼짐) — 키보드 두드리는 고양이, 드래그, 말풍선, 설정. `develop` 브랜치 도입 |
| 0.5 | 6 | `v0.5` | 개인 | Dock 친구: 키캡 톡톡, AI 에이전트 알림(`dockguard://`), 타이핑에 앞발 맞추기, 펫 선택 구조 |
| 0.6 | 7 | `v0.6` | 개인 | Dock 친구: Claude Code 한 번에 연결, 카피바라, 키 누른 순간에 앞발(입력 모니터링), 고양이 귀 고침 |
| 0.7 | 8 | `v0.7` | 개인 | Sparkle 자동 업데이트(설치하고 다시 열기). 첫 Sparkle 버전이라 이전 버전에서는 한 번 직접 받음 |
| 0.8 | 9 | `v0.8` | 개인 | Dock 친구: 세 번째 펫 기니피그(연필 손그림). Sparkle로 나가는 첫 업데이트 |
| 0.9 | 10 | `v0.9` | 개인 | Dock 친구: 키우기(타이핑으로 밥, 먹이기·똥 치우기·배고픔, 기본 꺼짐) |
| 0.10 | 11 | `v0.10` | 개인 | Dock 친구: 두드릴 것(키보드·피아노·드럼·다다미), 펫 오른쪽 클릭 메뉴 |
| 0.11 | 12 | `v0.11` | 개인 | Dock 친구: 네 번째 펫 강아지, 두드릴 것에 밥상·핑크 키보드 |
| 0.12 | 13 | `v0.12` | 개인 | Dock 친구: 다섯 번째 펫 사나운 치와와 |
| 0.13 | 14 | `v0.13` | 개인 | Dock 친구: 손그림 치와와 두 마리(정택ver.·JHver.) |
