import AppKit
import Observation

/// 앱 전체 상태: 저장되는 설정 + 모니터 배치 + 권한 + 이벤트 탭 상태.
@Observable
final class AppState {
    // MARK: 저장되는 설정 (UserDefaults)

    /// 막기 켜기/끄기
    var enabled: Bool {
        didSet {
            guard loaded else { return }
            defaults.set(enabled, forKey: Keys.enabled)
            CursorGuard.enabled.store(enabled, ordering: .relaxed)
            Log.app.notice("막기 \(self.enabled ? "켬" : "끔", privacy: .public)")
            tick()  // 끄면 이벤트 탭을 바로 멈추고, 켜면 바로 다시 시작
            if enabled { scheduleAutoMove(reason: "Dock 고정 켬", delay: .zero) }
        }
    }

    /// 지금 모니터 조합에서 Dock을 둘 모니터의 UUID.
    /// 메뉴에서 바꾸면 이 조합에 대해서만 기억한다 (예: 덮개 열림 = 내장, 클램쉘 = V28UE).
    var targetUUID: String? {
        didSet {
            guard loaded, !resolvingTarget, targetUUID != oldValue else { return }
            if let targetUUID {
                targetsByConfiguration[configurationKey] = targetUUID
                defaults.set(targetsByConfiguration, forKey: Keys.targetsByConfiguration)
            }
            updateLayout()
        }
    }

    /// 모니터 조합 키 → 대상 UUID
    private var targetsByConfiguration: [String: String] = [:]
    private var configurationKey = ""
    private var resolvingTarget = false

    // MARK: 현재 상태

    let permissions = PermissionMonitor()
    let loginItem = LoginItem()
    private(set) var displays: [DisplayInfo] = []
    /// 메뉴에 보여 줄 모니터 이름 (displays와 같은 순서, 이름이 겹치면 구분 표시)
    private(set) var displayNames: [String] = []
    private(set) var edges: [BlockedEdge] = []
    private(set) var tapState: TapState = .stopped
    /// Dock 위치. 옆이면 Dock이 모니터를 옮겨 다니지 않으므로 막기를 쉰다.
    private(set) var dockOrientation: DockOrientation = DockSettings.orientation()

    /// Dock이 지금 있는 모니터 (2초마다 갱신). 모르면 nil.
    private(set) var dockLocationIndex: Int?
    private(set) var dockLocation: String?
    /// 마지막 Dock 옮기기 결과
    private(set) var lastMoveResult: String?

    /// Dock이 대상이 아닌 모니터에 있다고 확인됐는지 (모르면 false)
    var isDockOffTarget: Bool {
        guard let at = dockLocationIndex, let target = DisplayLayout.targetIndex(of: targetUUID, in: displays) else { return false }
        return at != target
    }

    /// Dock 친구 보이기 (기본 꺼짐, PLAN.md 11장)
    var buddyEnabled: Bool {
        didSet {
            guard loaded, buddyEnabled != oldValue else { return }
            defaults.set(buddyEnabled, forKey: Keys.buddyEnabled)
            updateBuddy()
        }
    }
    /// 친구 창. 켰을 때만 만든다.
    private var buddy: BuddyController?

    /// Dock 친구 키우기: 타이핑으로 밥을 모아 먹이고, 똥을 치우고, 굶기면 배고파함 (기본 꺼짐, PLAN.md 18)
    var buddyNurture: Bool {
        didSet {
            guard loaded, buddyNurture != oldValue else { return }
            defaults.set(buddyNurture, forKey: Keys.buddyNurture)
            buddy?.setNurture(enabled: buddyNurture)
            repositionBuddy()
        }
    }
    /// 메뉴에 보일 키우기 상태 (친구가 켜져 있을 때만)
    private(set) var nurtureStatus: BuddyNurture?

    /// 메뉴의 "밥 주기"
    func feedBuddy() {
        buddy?.feed()
    }
    enum BuddySize: String, CaseIterable, Identifiable {
        case small, medium, large
        var id: String { rawValue }
        var scale: CGFloat { switch self { case .small: 0.75; case .medium: 1; case .large: 1.3 } }
        var label: String {
            switch self {
            case .small: String(localized: "작게")
            case .medium: String(localized: "보통")
            case .large: String(localized: "크게")
            }
        }
    }
    /// 설정 ▸ Dock 친구 ▸ 크기
    var buddySize: BuddySize {
        didSet {
            guard loaded, buddySize != oldValue else { return }
            defaults.set(buddySize.rawValue, forKey: Keys.buddySize)
            applyBuddyAppearance()
        }
    }
    /// 설정 ▸ Dock 친구 ▸ 투명도 (1 = 불투명)
    static let buddyOpacities: [Double] = [1, 0.75, 0.5]
    var buddyOpacity: Double {
        didSet {
            guard loaded, buddyOpacity != oldValue else { return }
            defaults.set(buddyOpacity, forKey: Keys.buddyOpacity)
            applyBuddyAppearance()
        }
    }
    /// 설정 ▸ Dock 친구 ▸ 종류. 펫 ID로 저장하고, 없는 ID면 기본 펫.
    var buddyCharacterID: String {
        didSet {
            guard loaded, buddyCharacterID != oldValue else { return }
            defaults.set(buddyCharacterID, forKey: Keys.buddyCharacter)
            guard !isTestHost else { return }
            buddy?.setCharacter(BuddyCharacters.character(id: buddyCharacterID))
        }
    }

    /// 설정 ▸ Dock 친구 ▸ 두드릴 것 (키보드·피아노·드럼·다다미). 물건 ID로 저장하고, 없는 ID면 키보드.
    var buddyPropID: String {
        didSet {
            guard loaded, buddyPropID != oldValue else { return }
            defaults.set(buddyPropID, forKey: Keys.buddyProp)
            guard !isTestHost else { return }
            buddy?.setProp(BuddyProps.prop(id: buddyPropID))
        }
    }

    /// 설정 ▸ Dock 친구 ▸ 자리 (Dock 오른쪽·왼쪽)
    var buddyCorner: BuddyCorner {
        didSet {
            guard loaded, buddyCorner != oldValue else { return }
            defaults.set(buddyCorner.rawValue, forKey: Keys.buddyCorner)
            repositionBuddy()
        }
    }

    /// 드래그해 놓은 친구 자리: 모니터 조합 키 → [x, y] (Cocoa 좌표)
    private var buddyPositions: [String: [Double]] = [:]
    /// 지금 모니터 조합에서 친구를 옮긴 적이 있는지 (메뉴의 "위치 초기화" 표시용)
    var hasCustomBuddyPosition: Bool { buddyPositions[configurationKey] != nil }
    /// 진단 정보용: 친구 자리와 Dock 막대 위치
    var buddyDiagnostics: (frame: CGRect?, dockBar: CGRect?, typingRate: Double, peakTypingRate: Double) {
        (buddy?.lastFrame, buddy?.lastDockBar, buddy?.typingRate ?? 0, buddy?.peakTypingRate ?? 0)
    }

    /// 단축키(⌃⌥⌘D)로 "Dock 고정" 켜기/끄기
    var hotKeyEnabled: Bool {
        didSet {
            guard loaded else { return }
            defaults.set(hotKeyEnabled, forKey: Keys.hotKeyEnabled)
            updateHotKey()
        }
    }
    /// 단축키를 켰는데 등록하지 못했을 때 true (다른 앱이 같은 조합을 씀 등)
    private(set) var hotKeyFailed = false
    private var hotKey: HotKey?

    /// 하루 한 번 자동으로 새 버전 확인 (기본 꺼짐 — 끄면 앱은 네트워크를 전혀 쓰지 않는다).
    /// 확인·받기·설치는 Sparkle이 한다 (`AppUpdater`, 0.7부터).
    var autoCheckUpdates: Bool {
        didSet {
            guard loaded else { return }
            defaults.set(autoCheckUpdates, forKey: Keys.autoCheckUpdates)
            updater?.automaticallyChecksForUpdates = autoCheckUpdates
            Log.app.notice("업데이트 자동 확인 \(self.autoCheckUpdates ? "켬" : "끔", privacy: .public)")
        }
    }

    /// Sparkle 업데이트. 테스트 호스트에서는 만들지 않는다.
    private var updater: AppUpdater?

    /// 메뉴 언어. 시스템 설정을 따르거나 한국어·영어로 고정한다. 바꾸면 다시 시작해야 적용된다.
    enum AppLanguage: String, CaseIterable, Identifiable {
        case system, ko, en
        var id: String { rawValue }
        /// 언어 이름은 그 언어로 표시한다 (다른 언어 메뉴에서도 알아볼 수 있게)
        var nativeName: String {
            switch self {
            case .system: String(localized: "시스템 설정 따름")
            case .ko: "한국어"
            case .en: "English"
            }
        }
    }

    var appLanguage: AppLanguage {
        didSet {
            guard loaded, appLanguage != oldValue else { return }
            defaults.set(appLanguage.rawValue, forKey: Keys.appLanguage)
            // macOS가 앱별 언어를 고를 때 보는 키. 앱 실행 시에만 읽으므로 다시 시작해야 적용된다.
            if appLanguage == .system {
                defaults.removeObject(forKey: Keys.appleLanguages)
            } else {
                defaults.set([appLanguage.rawValue], forKey: Keys.appleLanguages)
            }
            Log.app.notice("메뉴 언어 \(self.appLanguage.rawValue, privacy: .public) (다시 시작하면 적용)")
        }
    }
    /// 앱을 켤 때의 언어 설정. 지금 설정과 다르면 메뉴에 "다시 시작" 안내를 띄운다.
    private var launchLanguage: AppLanguage = .system
    var isRestartNeededForLanguage: Bool { appLanguage != launchLanguage }

    /// 앱을 다시 시작한다 (언어 변경 적용용). 1초 뒤 다시 열고 지금 앱은 끝낸다.
    func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        // 앱 경로는 인자($0)로 넘겨서 셸 명령에 섞이지 않게 한다.
        process.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundleURL.path]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            Log.app.error("다시 시작 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 대상이 바뀌거나 모니터 조합이 바뀌면 Dock을 자동으로 대상 모니터로 옮긴다
    var autoMoveDock: Bool {
        didSet {
            guard loaded else { return }
            defaults.set(autoMoveDock, forKey: Keys.autoMoveDock)
            if autoMoveDock { scheduleAutoMove(reason: "자동 옮기기 켬", delay: .zero) }
        }
    }
    private(set) var isMovingDock = false

    /// 막기가 지금 실제로 필요한지 (켜져 있고, Dock이 아래에 있음)
    var isGuardNeeded: Bool { enabled && dockOrientation.movesBetweenDisplays }
    private(set) var stats = Stats()

    struct Stats: Equatable {
        var events = 0
        var blocks = 0
        var reenables = 0
        var restarts = 0
    }

    /// 메뉴에 경고를 띄워야 하는 상태인지
    var hasProblem: Bool {
        !permissions.isTrusted || tapState == .failed
    }

    /// 메뉴 막대 아이콘: 문제 있음 ⚠️ / 실제로 고정 중 🔒 / 쉬는 중·꺼짐
    var menuBarIcon: MenuBarIcon.Kind {
        if hasProblem { return .problem }
        return isGuardNeeded && tapState == .running ? .locked : .unlocked
    }

    /// 지금 대상 모니터 이름 (메뉴 표시용)
    var targetName: String? {
        DisplayLayout.targetIndex(of: targetUUID, in: displays).map { displayNames[$0] }
    }

    // MARK: -

    private let defaults: UserDefaults
    /// 단위 테스트 호스트로 실행 중인지. 이때는 권한 요청·이벤트 탭·단축키·Dock 옮기기 같은 부작용을 내지 않는다.
    private let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    private enum Keys {
        static let enabled = "enabled"
        /// 기본 대상: 아직 고른 적 없는 조합에서 이 모니터가 연결돼 있으면 대상으로 쓴다 (5단계에서 저장한 값)
        static let fallbackTarget = "targetDisplayUUID"
        static let targetsByConfiguration = "targetsByConfiguration"
        /// 막을 때 아래 끝에서 추가로 띄울 거리(pt). 메뉴에는 없고 `defaults write`로만 바꾼다 (다음 실행부터 적용).
        static let edgeMargin = "edgeMargin"
        static let autoMoveDock = "autoMoveDock"
        static let hotKeyEnabled = "hotKeyEnabled"
        static let autoCheckUpdates = "autoCheckUpdates"
        static let appLanguage = "appLanguage"
        static let buddyEnabled = "buddyEnabled"
        static let buddyPositions = "buddyPositions"
        static let buddySize = "buddySize"
        static let buddyOpacity = "buddyOpacity"
        static let buddyCorner = "buddyCorner"
        static let buddyCharacter = "buddyCharacter"
        static let buddyProp = "buddyProp"
        static let buddyNurture = "buddyNurture"
        static let appleLanguages = "AppleLanguages"
    }

    /// 지금 적용 중인 여백 (진단 정보 표시용)
    private(set) var edgeMargin = CursorGuard.defaultMargin

    /// init에서 저장된 설정을 읽는 동안에는 didSet이 저장·재계산하지 않게 한다.
    private var loaded = false
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var menuObserver: NSObjectProtocol?
    private var displayWatcher: DisplayWatcher?

    /// - Parameter defaults: 설정 저장소. 테스트에서는 임시 저장소를 넣는다.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Keys.enabled: true, Keys.autoMoveDock: true, Keys.hotKeyEnabled: false, Keys.autoCheckUpdates: false, Keys.buddyEnabled: false, Keys.buddyOpacity: 1.0, Keys.buddyNurture: false])
        enabled = defaults.bool(forKey: Keys.enabled)
        autoMoveDock = defaults.bool(forKey: Keys.autoMoveDock)
        hotKeyEnabled = defaults.bool(forKey: Keys.hotKeyEnabled)
        autoCheckUpdates = defaults.bool(forKey: Keys.autoCheckUpdates)
        buddyEnabled = defaults.bool(forKey: Keys.buddyEnabled)
        buddyNurture = defaults.bool(forKey: Keys.buddyNurture)
        buddyPositions = defaults.dictionary(forKey: Keys.buddyPositions) as? [String: [Double]] ?? [:]
        buddySize = defaults.string(forKey: Keys.buddySize).flatMap(BuddySize.init(rawValue:)) ?? .medium
        buddyOpacity = min(max(defaults.double(forKey: Keys.buddyOpacity), 0.2), 1)
        buddyCorner = defaults.string(forKey: Keys.buddyCorner).flatMap(BuddyCorner.init(rawValue:)) ?? .right
        // 없는 펫(지웠거나 더 새 버전에서 저장)이면 기본 펫으로
        buddyCharacterID = BuddyCharacters.character(id: defaults.string(forKey: Keys.buddyCharacter)).id
        buddyPropID = BuddyProps.prop(id: defaults.string(forKey: Keys.buddyProp)).id
        appLanguage = defaults.string(forKey: Keys.appLanguage).flatMap(AppLanguage.init(rawValue:)) ?? .system
        launchLanguage = appLanguage
        targetsByConfiguration = defaults.dictionary(forKey: Keys.targetsByConfiguration) as? [String: String] ?? [:]
        if defaults.object(forKey: Keys.edgeMargin) != nil {
            let r = CursorGuard.marginRange
            edgeMargin = min(max(defaults.double(forKey: Keys.edgeMargin), r.lowerBound), r.upperBound)
        }
        let margin = edgeMargin
        CursorGuard.margin.withLock { $0 = margin }
        CursorGuard.enabled.store(enabled, ordering: .relaxed)
        loaded = true

        // 단위 테스트 호스트로 실행될 때는 설정만 읽고 끝낸다 (권한 요청·이벤트 탭·감시를 시작하지 않음).
        guard !isTestHost else { return }

        Log.app.notice("시작 · 손쉬운 사용 권한: \(self.permissions.isTrusted ? "허용됨" : "없음", privacy: .public) · 여백 \(self.edgeMargin, privacy: .public)pt · Dock 위치 \(self.dockOrientation.rawValue, privacy: .public)")
        updateLayout()
        updateHotKey()
        updateBuddy()
        refreshClaudeState(force: true)
        updater = AppUpdater()
        updater?.automaticallyChecksForUpdates = autoCheckUpdates
        permissions.requestIfFirstLaunch()
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                Log.app.notice("잠자기에서 깨어남 → 탭 점검")
                self?.tick()
            }
        }
        // 메뉴를 열 때 로그인 항목 상태를 다시 읽는다 (시스템 설정에서 바꿨을 수 있음).
        // 메뉴 막대 메뉴도 NSMenu라서 여는 순간 이 알림이 온다.
        menuObserver = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.loginItem.refresh()
                self?.refreshDockLocation()
            }
        }
        displayWatcher = DisplayWatcher(
            onBegin: {
                // 바뀌는 동안은 옛 배치로 막지 않는다 (잠깐 Dock이 넘어갈 수 있는 쪽이 커서가 엉뚱하게 걸리는 쪽보다 낫다)
                CursorGuard.edges.withLock { $0 = [] }
            },
            onSettled: { [weak self] in
                self?.updateLayout()
            }
        )
    }

    // MARK: 모니터 배치

    /// 모니터 목록을 다시 읽고 막을 구간을 다시 계산한다.
    func updateLayout() {
        displays = DisplayLayout.current()
        displayNames = DisplayLayout.menuNames(displays.map { ($0.name, $0.bounds) })

        // 이 모니터 조합의 대상을 정한다 (고른 적 있으면 그것, 없으면 기본 대상 또는 주 모니터)
        configurationKey = DisplayLayout.configurationKey(displays)
        let resolved = DisplayLayout.resolveTarget(
            saved: targetsByConfiguration[configurationKey],
            fallback: defaults.string(forKey: Keys.fallbackTarget),
            displays: displays
        )
        resolvingTarget = true
        targetUUID = resolved
        resolvingTarget = false
        if defaults.string(forKey: Keys.fallbackTarget) == nil, let resolved {
            defaults.set(resolved, forKey: Keys.fallbackTarget)  // 처음 실행
        }

        let target = DisplayLayout.targetIndex(of: targetUUID, in: displays)
        let targetName = target.map { displayNames[$0] } ?? "-"

        // 대상이 없으면(모니터가 하나도 없을 때) blockedEdges가 빈 배열을 돌려준다 → 막기 멈춤
        edges = DisplayLayout.blockedEdges(bounds: displays.map(\.bounds), targetIndex: target)
        let newEdges = edges
        CursorGuard.edges.withLock { $0 = newEdges }

        let described = newEdges.map { "y \(Int($0.edgeY)) x \(Int($0.minX))~\(Int($0.maxX))" }
        refreshDockLocation()
        repositionBuddy()
        scheduleAutoMove(reason: "배치·대상 확인")
        Log.app.notice("""
            모니터 \(self.displays.count, privacy: .public)대 · 대상: \(targetName, privacy: .public) \
            · 막는 구간 \(described, privacy: .public)
            """)
    }

    // MARK: 새 버전 확인

    /// 메뉴 "업데이트 확인…" — 누를 때만 네트워크를 쓴다. 새 버전이 있으면 Sparkle 창에서 바로 설치.
    func checkForUpdates() {
        Log.app.notice("업데이트 확인 (Sparkle)")
        updater?.checkForUpdates()
    }

    // MARK: Dock 친구

    private func updateBuddy() {
        guard !isTestHost else { return }
        if buddyEnabled {
            // 앞발을 키 누른 순간에 맞추려고 입력 모니터링 권한을 묻는다 (시스템이 처음 한 번만 창을 띄움).
            // 거절해도 친구는 그대로 동작한다 (macOS 누적 횟수로 봄).
            if !KeyPressTap.hasPermission {
                let granted = KeyPressTap.requestPermission()
                Log.app.notice("입력 모니터링 권한: \(granted ? "허용됨" : "없음 (누적 횟수로 봄)", privacy: .public)")
            }
            if buddy == nil {
                let controller = BuddyController()
                controller.onMoved = { [weak self] origin in self?.saveBuddyPosition(origin) }
                controller.onNurtureChanged = { [weak self] n in
                    guard let self, self.nurtureStatus != n else { return }
                    self.nurtureStatus = n
                }
                controller.setNurture(enabled: buddyNurture)
                controller.setAppearance(scale: buddySize.scale, opacity: buddyOpacity)
                controller.setCharacter(BuddyCharacters.character(id: buddyCharacterID))
                controller.setProp(BuddyProps.prop(id: buddyPropID))
                controller.contextMenu = { [weak self] in self?.buddyContextMenu() }
                buddy = controller
            }
            buddy?.show()
            repositionBuddy()
        } else {
            buddy?.hide()
            buddy = nil   // 꺼져 있을 때는 아무것도 남기지 않는다
            nurtureStatus = nil
        }
    }

    // MARK: AI 에이전트 알림 (PLAN.md 13)

    /// `dockguard://buddy/<working|done|attention>`을 받는다. 친구가 꺼져 있으면 무시.
    func handleURL(_ url: URL) {
        guard let signal = BuddySignal(url: url) else {
            Log.app.notice("모르는 주소 무시: \(url.scheme ?? "", privacy: .public)://\(url.host() ?? "", privacy: .public)")
            return
        }
        Log.app.notice("에이전트 신호: \(signal.rawValue, privacy: .public)\(self.buddy == nil ? " (친구 꺼짐 → 무시)" : "", privacy: .public)")
        buddy?.receive(signal)
    }

    func previewAgentSignal(_ signal: BuddySignal) {
        buddy?.receive(signal)
    }

    static let agentHelpPage = URL(string: "https://github.com/JaeHyeon-Cho/DockGuard#ai-agent-alerts")!

    /// 직접 넣고 싶은 사람을 위한 훅 설정 글 (`ClaudeHooks`와 같은 내용)
    static var agentHookSettings: String {
        let data = try! JSONSerialization.data(withJSONObject: ["hooks": ClaudeHooks.adding(to: nil)],
                                               options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: Claude Code 연결 (PLAN.md 14)

    /// Claude Code 설정 파일. 테스트 호스트에서는 진짜 파일을 보지 않는다.
    private var claudeInstaller: ClaudeHookInstaller? {
        isTestHost ? nil : ClaudeHookInstaller(settingsURL: ClaudeHookInstaller.defaultURL)
    }
    /// 메뉴에 보일 연결 상태 (2초마다, 파일이 바뀌었을 때만 다시 읽음)
    private(set) var claudeState: ClaudeHookInstaller.State = .noClaude
    private var claudeSettingsStamp: Date?

    func refreshClaudeState(force: Bool = false) {
        guard let installer = claudeInstaller else { return }
        let stamp = (try? FileManager.default.attributesOfItem(atPath: installer.settingsURL.resolvingSymlinksInPath().path))?[.modificationDate] as? Date
        guard force || stamp != claudeSettingsStamp else { return }
        claudeSettingsStamp = stamp
        let new = installer.state()
        if new != claudeState { claudeState = new }
    }

    /// 메뉴 "Claude Code에 연결하기…": 확인을 받고 훅을 넣는다.
    func connectClaudeCode() {
        guard let installer = claudeInstaller else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Claude Code에 연결할까요?")
        alert.informativeText = String(localized: "~/.claude/settings.json에 DockGuard 훅 3개(작업 시작 · 끝 · 권한 확인)를 넣습니다.\n\n이미 있는 설정과 훅은 그대로 두고, 바꾸기 전 파일을 같은 폴더에 백업합니다. 보통 열려 있는 Claude Code에도 바로 적용돼요.")
        alert.addButton(withTitle: String(localized: "연결"))
        alert.addButton(withTitle: String(localized: "취소"))
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let backup = try installer.install()
            Log.app.notice("Claude Code 연결 (백업: \(backup?.lastPathComponent ?? "없음", privacy: .public))")
            refreshClaudeState(force: true)
            buddy?.announce(String(localized: "Claude Code에 연결했어요!"))
        } catch {
            showClaudeError(error)
        }
    }

    /// 메뉴 "Claude Code 연결 끊기…": DockGuard 훅만 뺀다.
    func disconnectClaudeCode() {
        guard let installer = claudeInstaller else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Claude Code 연결을 끊을까요?")
        alert.informativeText = String(localized: "~/.claude/settings.json에서 DockGuard 훅만 지웁니다. 다른 설정과 훅은 그대로예요. 바꾸기 전 파일은 같은 폴더에 백업합니다.")
        alert.addButton(withTitle: String(localized: "연결 끊기"))
        alert.addButton(withTitle: String(localized: "취소"))
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let backup = try installer.uninstall()
            Log.app.notice("Claude Code 연결 끊음 (백업: \(backup?.lastPathComponent ?? "없음", privacy: .public))")
            refreshClaudeState(force: true)
        } catch {
            showClaudeError(error)
        }
    }

    private func showClaudeError(_ error: Error) {
        Log.app.error("Claude Code 설정 실패: \(error.localizedDescription, privacy: .public)")
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Claude Code 설정을 바꾸지 못했어요")
        alert.informativeText = error.localizedDescription
        NSApp.activate()
        alert.runModal()
        refreshClaudeState(force: true)
    }

    func copyAgentHookSettings() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Self.agentHookSettings, forType: .string)
        buddy?.announce(String(localized: "설정을 복사했어요"))
        Log.app.notice("에이전트 훅 설정 복사")
    }

    private func repositionBuddy() {
        buddy?.reposition(
            displays: displays,
            dockIndex: dockLocationIndex,
            targetIndex: DisplayLayout.targetIndex(of: targetUUID, in: displays),
            orientation: dockOrientation,
            corner: buddyCorner,
            customOrigin: buddyPositions[configurationKey].flatMap { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil }
        )
    }

    private func applyBuddyAppearance() {
        guard !isTestHost else { return }
        buddy?.setAppearance(scale: buddySize.scale, opacity: buddyOpacity)
        repositionBuddy()
    }

    private func saveBuddyPosition(_ origin: CGPoint) {
        buddyPositions[configurationKey] = [Double(origin.x), Double(origin.y)]
        defaults.set(buddyPositions, forKey: Keys.buddyPositions)
    }

    /// 메뉴 "Dock 친구 위치 초기화": 이 모니터 조합에서 옮긴 자리를 지우고 Dock 옆으로
    func resetBuddyPosition() {
        buddyPositions[configurationKey] = nil
        defaults.set(buddyPositions, forKey: Keys.buddyPositions)
        repositionBuddy()
        Log.app.notice("Dock 친구 위치 초기화")
    }

    // MARK: 단축키

    private func updateHotKey() {
        guard !isTestHost else { return }
        hotKey?.unregister()
        hotKey = nil
        hotKeyFailed = false
        guard hotKeyEnabled else { return }
        hotKey = HotKey { [weak self] in
            guard let self else { return }
            self.enabled.toggle()
            Log.app.notice("단축키 \(HotKey.defaultLabel, privacy: .public) → 막기 \(self.enabled ? "켬" : "끔", privacy: .public)")
        }
        hotKeyFailed = hotKey == nil
        Log.app.notice("단축키 \(HotKey.defaultLabel, privacy: .public) \(self.hotKeyFailed ? "등록 실패" : "등록", privacy: .public)")
    }

    // MARK: Dock 위치 · 옮기기

    func refreshDockLocation() {
        let found = DockLocator.locate(in: displays)
        if found?.index != dockLocationIndex { dockLocationIndex = found?.index }
        let text = found.map { "\(displayNames[$0.index]) (\($0.method.label))" } ?? String(localized: "알 수 없음")
        if text != dockLocation { dockLocation = text }
    }

    /// 메뉴 버튼: Dock을 지금 대상 모니터로 옮긴다. 사용자가 누른 것이므로 바로 실행.
    func moveDockToTarget() {
        autoMoveTask?.cancel()
        Task { await runMove(reason: "직접") }
    }

    /// 앱 시작·대상 변경·모니터 변경 뒤에 Dock이 대상이 아닌 모니터에 있으면 자동으로 옮긴다.
    /// - 위치를 알 수 없으면 하지 않는다 (엉뚱하게 커서를 움직이지 않게).
    /// - 사용자가 마우스를 쓰는 중이면 손을 뗄 때까지 기다린다 (최대 `autoMoveMaxWait`).
    /// - 실패해도 다시 시도하지 않는다. 다음 계기(대상·모니터 변경)에서만 다시.
    private func scheduleAutoMove(reason: String, delay: Duration = .seconds(1)) {
        autoMoveTask?.cancel()
        guard !isTestHost, autoMoveDock, isGuardNeeded, permissions.isTrusted else { return }
        autoMoveTask = Task {
            try? await Task.sleep(for: delay)  // 모니터 변경 직후에는 Dock이 스스로 자리를 잡을 시간을 준다
            let waitUntil = Date().addingTimeInterval(Self.autoMoveMaxWait)
            while DockMover.isUserUsingMouse {
                guard !Task.isCancelled, Date() < waitUntil else {
                    Log.app.notice("Dock 자동 옮기기 건너뜀 (\(reason, privacy: .public)): 마우스 사용 중")
                    return
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled, autoMoveDock, isGuardNeeded else { return }
            refreshDockLocation()
            guard let at = dockLocationIndex, let target = DisplayLayout.targetIndex(of: targetUUID, in: displays), at != target else { return }
            await runMove(reason: reason)
        }
    }
    private static let autoMoveMaxWait: TimeInterval = 10
    private var autoMoveTask: Task<Void, Never>?

    private func runMove(reason: String) async {
        guard !isMovingDock, let target = DisplayLayout.targetIndex(of: targetUUID, in: displays) else { return }
        isMovingDock = true
        defer { isMovingDock = false }
        let r = await DockMover.moveDock(to: target, displays: displays, names: displayNames)
        lastMoveResult = r.moved
            ? String(localized: "옮김 · \(r.before) → \(r.after)")
            : String(localized: "옮기지 못함 · Dock 위치: \(r.after)")
        Log.app.notice("Dock 옮기기 (\(reason, privacy: .public)): \(self.lastMoveResult ?? "", privacy: .public) · \(r.elapsed, format: .fixed(precision: 2), privacy: .public)초")
        refreshDockLocation()
    }

    // MARK: 이벤트 탭

    func retryTap() {
        CursorGuard.stop()
        tick()
    }

    private var tickCount = 0

    private func tick() {
        guard !isTestHost else { return }
        permissions.refresh()
        tickCount += 1
        if tickCount % 4 == 0 {  // 2초마다 (시스템 설정에서 바꿨을 수 있음)
            refreshDockLocation()
            let orientation = DockSettings.orientation()
            if orientation != dockOrientation {
                dockOrientation = orientation
                Log.app.notice("Dock 위치 \(orientation.rawValue, privacy: .public) → 막기 \(orientation.movesBetweenDisplays ? "필요" : "쉼", privacy: .public)")
                if orientation.movesBetweenDisplays { scheduleAutoMove(reason: "Dock이 아래로 돌아옴") }
            }
            // Dock 방향을 먼저 반영한 뒤 자리를 잡는다 (Dock이 커지거나 옮겨졌을 수 있음)
            repositionBuddy()
            buddy?.checkFullScreen()
            refreshClaudeState()
        }

        // 탭은 "권한 있음 + 막기 켜짐 + Dock이 아래"일 때만 돈다. 아니면 마우스 이동을 아예 받지 않는다.
        if permissions.isTrusted && isGuardNeeded {
            switch CursorGuard.state {
            case .stopped:
                CursorGuard.start()        // 처음 시작, 또는 탭이 죽어서 다시 만들기
            case .starting, .running:
                CursorGuard.healthCheck()  // 꺼졌으면 켜고, 무효가 됐으면 다음 tick에 다시 만든다
            case .failed:
                break                      // 메뉴의 "다시 시도"로만 (무한 재시도 방지)
            }
        } else if CursorGuard.state != .stopped {
            // 권한이 사라졌거나, 막기를 껐거나, Dock이 옆으로 갔음 → 탭을 바로 끈다. 조건이 돌아오면 다시 켠다.
            CursorGuard.stop()
        }

        tapState = CursorGuard.state
        let newStats = Stats(
            events: CursorGuard.eventCount.load(ordering: .relaxed),
            blocks: CursorGuard.blockCount.load(ordering: .relaxed),
            reenables: CursorGuard.reenableCount.load(ordering: .relaxed),
            restarts: CursorGuard.restartCount.load(ordering: .relaxed)
        )
        if newStats != stats { stats = newStats }
    }
}
