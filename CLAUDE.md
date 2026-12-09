# DockGuard

멀티 모니터에서 Dock이 다른 모니터로 넘어가지 않게 고정하는 macOS 메뉴 막대 앱 (Swift 6.2 / SwiftUI, Xcode 26+, macOS 15+).
설계와 진행 기록은 `PLAN.md`, 사용자 문서는 `README.md`(영어)·`README.ko.md`(한국어).
개발은 `develop` 브랜치에서 하고, 배포할 때 `develop` → `main` PR로 합친다 (자세한 건 아래 규칙 문서).

## 버전 · 배포

버전 번호, 태그, GitHub Release, 서명 규칙과 배포 순서는 아래 문서를 따른다. 버전을 올리거나 배포하기 전에 반드시 읽는다.

@docs/VERSIONING.md

## 자주 쓰는 명령

```bash
# 테스트
xcodebuild test -project DockGuard.xcodeproj -scheme DockGuard -derivedDataPath build/DerivedData
# Release 빌드 → 이 Mac에 설치·실행
xcodebuild -project DockGuard.xcodeproj -scheme DockGuard -configuration Release -derivedDataPath build/DerivedData build
pkill -x DockGuard; ditto build/DerivedData/Build/Products/Release/DockGuard.app /Applications/DockGuard.app && open /Applications/DockGuard.app
# 로그 (zsh의 log 내장 명령과 겹치므로 전체 경로로)
/usr/bin/log show --last 5m --predicate 'subsystem == "local.dockguard.DockGuard"' --style compact
```

- 영어 메뉴로 실행: 앱을 먼저 종료한 뒤 `open -a DockGuard --args -AppleLanguages '(en)'` (실행 중이면 인자가 무시됨)
- 지역화 키 확인: `xcodebuild -exportLocalizations -project DockGuard.xcodeproj -localizationPath <폴더> -exportLanguage en`

## 규칙

- **서명**: 팀 ID는 `Config/Local.xcconfig`(git에 올리지 않음)에만 둔다. 프로젝트 파일이나 커밋에 팀 ID·인증서 이름·개인 정보를 넣지 않는다. 커밋 전에 스테이징된 파일을 검색해 확인한다.
- **문구**: 메뉴 등 사용자에게 보이는 문구는 한국어로 쓰고 `DockGuard/Localizable.xcstrings`에 영어 번역과 한국어 항목을 함께 넣는다. SwiftUI 밖의 문구는 `String(localized:)`. 로그(`Log`)는 한국어 그대로 두고 지역화하지 않는다.
- **테스트**: 테스트 호스트에서는 `AppState`가 이벤트 탭·단축키·Dock 옮기기·권한 요청을 하지 않는다(`isTestHost`). 지역화된 문구를 비교하는 테스트는 `String(localized:)`로 기대값을 만들어 언어와 상관없이 통과하게 한다 (CI는 영어 환경).
- **동시성**: 앱 타깃 기본 격리는 MainActor. 이벤트 탭 콜백·C 콜백 쪽 코드는 `nonisolated`, 공유 상태는 `Mutex`/`Atomic`.
- **기록**: 단계를 마치면 `PLAN.md`에 무엇을 했고 무엇을 확인했는지(수동 확인 여부 포함) 적는다.
- 문서·주석·커밋 메시지는 한국어.
