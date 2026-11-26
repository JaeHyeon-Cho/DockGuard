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

    var menuBarSymbol: String {
        if hasProblem { return "exclamationmark.triangle" }
        return enabled ? "dock.rectangle" : "rectangle.dashed"
    }

    // MARK: -

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let enabled = "enabled"
        /// 기본 대상: 아직 고른 적 없는 조합에서 이 모니터가 연결돼 있으면 대상으로 쓴다 (5단계에서 저장한 값)
        static let fallbackTarget = "targetDisplayUUID"
        static let targetsByConfiguration = "targetsByConfiguration"
    }

    /// init에서 저장된 설정을 읽는 동안에는 didSet이 저장·재계산하지 않게 한다.
    private var loaded = false
    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var displayWatcher: DisplayWatcher?

    init() {
        defaults.register(defaults: [Keys.enabled: true])
        enabled = defaults.bool(forKey: Keys.enabled)
        targetsByConfiguration = defaults.dictionary(forKey: Keys.targetsByConfiguration) as? [String: String] ?? [:]
        CursorGuard.enabled.store(enabled, ordering: .relaxed)
        loaded = true

        // 단위 테스트 호스트로 실행될 때는 권한 요청·이벤트 탭을 시작하지 않는다.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        Log.app.notice("시작 · 손쉬운 사용 권한: \(self.permissions.isTrusted ? "허용됨" : "없음", privacy: .public)")
        updateLayout()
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
        Log.app.notice("""
            모니터 \(self.displays.count, privacy: .public)대 · 대상: \(targetName, privacy: .public) \
            · 막는 구간 \(described, privacy: .public)
            """)
    }

    // MARK: 이벤트 탭

    func retryTap() {
        CursorGuard.stop()
        tick()
    }

    private var tickCount = 0

    private func tick() {
        permissions.refresh()
        tickCount += 1
        if tickCount % 4 == 0 { loginItem.refresh() }  // 2초마다 (시스템 설정에서 바꿨을 수 있음)

        if permissions.isTrusted {
            switch CursorGuard.state {
            case .stopped:
                CursorGuard.start()        // 처음 시작, 또는 탭이 죽어서 다시 만들기
            case .starting, .running:
                CursorGuard.healthCheck()  // 꺼졌으면 켜고, 무효가 됐으면 다음 tick에 다시 만든다
            case .failed:
                break                      // 메뉴의 "다시 시도"로만 (무한 재시도 방지)
            }
        } else if CursorGuard.state != .stopped {
            // 실행 중에 권한이 사라짐 → 탭을 바로 끈다. 권한이 돌아오면 다시 켠다.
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
