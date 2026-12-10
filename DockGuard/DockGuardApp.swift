import SwiftUI

@main
struct DockGuardApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var state: AppState

    init() {
        let state = AppState()
        _state = State(initialValue: state)
        AppDelegate.onOpenURL = { state.handleURL($0) }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent(state: state)
        } label: {
            Image(nsImage: MenuBarIcon.image(state.menuBarIcon))
        }
    }
}

/// `dockguard://` 주소를 받는다 (AI 에이전트 알림, PLAN.md 13).
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var onOpenURL: ((URL) -> Void)?

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { Self.onOpenURL?($0) }
    }
}

/// 메뉴 구성
/// - 맨 위: 바로 손봐야 하는 문제
/// - 자주 쓰는 것: Dock 고정, Dock 둘 모니터, Dock 옮기기
/// - 설정 하위 메뉴: 한 번 정하면 잘 안 바꾸는 옵션
/// - 업데이트 확인, 진단 정보, 종료
struct MenuContent: View {
    @Bindable var state: AppState

    var body: some View {
        problems

        Toggle("Dock 고정", isOn: $state.enabled)
        if state.enabled && !state.dockOrientation.movesBetweenDisplays {
            Text("Dock이 화면 옆에 있어서 막지 않아요")
        }

        targetMenu

        if state.isGuardNeeded {
            if state.isMovingDock {
                Text("Dock 옮기는 중… (마우스를 움직이지 마세요)")
            } else if state.isDockOffTarget {
                Text("⚠️ Dock이 지금 다른 모니터에 있어요")
            }
            Button("Dock을 대상 모니터로 옮기기") { state.moveDockToTarget() }
                .disabled(state.isMovingDock)
        }

        Toggle("Dock 친구 보이기", isOn: $state.buddyEnabled)
        if state.buddyEnabled && state.hasCustomBuddyPosition {
            Button("Dock 친구 위치 초기화") { state.resetBuddyPosition() }
        }

        Divider()
        settingsMenu
        Button("업데이트 확인…") { state.checkForUpdates() }
        diagnostics

        Divider()
        Button("DockGuard 종료") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// 지금 막기가 제대로 동작하지 않는 이유 — 사용자가 손봐야 하는 것만
    @ViewBuilder
    private var problems: some View {
        if !state.permissions.isTrusted {
            Text("⚠️ 손쉬운 사용 권한 필요")
            Button("권한 요청…") { state.permissions.request() }
            Button("시스템 설정 열기…") { Permissions.openSettings() }
            Text("목록에 DockGuard가 이미 켜져 있는데도 안 되면 −로 지우고 다시 추가하세요")
            Divider()
        } else if state.tapState == .failed {
            Text("⚠️ 커서 감시를 시작하지 못함")
            Button("다시 시도") { state.retryTap() }
            Divider()
        }
        if state.loginItem.needsApproval {
            Text("⚠️ 로그인 시 자동 실행을 허용해 주세요")
            Button("로그인 항목 설정 열기…") { state.loginItem.openSettings() }
            Divider()
        }
    }

    /// "Dock 둘 모니터: 내장 Retina 디스플레이" ▸ 모니터 목록
    private var targetMenu: some View {
        Menu {
            Picker(selection: $state.targetUUID) {
                ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                    Text(verbatim: state.displayNames[index]).tag(Optional(display.uuid))
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
            Divider()
            Text("모니터 조합마다 따로 기억합니다")
            Text("(예: 노트북 덮개를 닫았을 때와 열었을 때)")
        } label: {
            if let name = state.targetName {
                Text("Dock 둘 모니터: \(name)")
            } else {
                Text("Dock 둘 모니터")
            }
        }
    }

    private var settingsMenu: some View {
        Menu("설정") {
            Toggle("대상이 바뀌면 Dock 자동으로 옮기기", isOn: $state.autoMoveDock)
            Toggle("단축키 \(HotKey.defaultLabel)로 Dock 고정 켜기/끄기", isOn: $state.hotKeyEnabled)
            if state.hotKeyFailed {
                Text("⚠️ \(HotKey.defaultLabel)를 다른 앱이 쓰고 있어 등록하지 못했어요")
            }
            Toggle("로그인 시 자동 실행", isOn: Binding(
                get: { state.loginItem.isEnabled || state.loginItem.needsApproval },
                set: { state.loginItem.setEnabled($0) }
            ))
            if let error = state.loginItem.lastError {
                Text("⚠️ 자동 실행 설정 실패: \(error)")
            }
            Divider()
            buddyMenu
            Divider()
            Toggle("하루 한 번 자동으로 업데이트 확인", isOn: $state.autoCheckUpdates)
            Divider()
            Picker("언어", selection: $state.appLanguage) {
                ForEach(AppState.AppLanguage.allCases) { language in
                    Text(verbatim: language.nativeName).tag(language)
                }
            }
            if state.isRestartNeededForLanguage {
                Text("언어는 다시 시작하면 바뀌어요")
                Button("지금 다시 시작") { state.relaunch() }
            }
        }
    }

    private var buddyMenu: some View {
        Menu("Dock 친구") {
            // 펫이 둘 이상일 때만 보인다 (BuddyCharacters.all)
            if BuddyCharacters.isSelectable {
                Picker("종류", selection: $state.buddyCharacterID) {
                    ForEach(BuddyCharacters.all, id: \.id) { Text(verbatim: $0.name).tag($0.id) }
                }
            }
            Picker("두드릴 것", selection: $state.buddyPropID) {
                ForEach(BuddyProps.all, id: \.id) { Text(verbatim: $0.name).tag($0.id) }
            }
            Picker("크기", selection: $state.buddySize) {
                ForEach(AppState.BuddySize.allCases) { Text(verbatim: $0.label).tag($0) }
            }
            Picker("투명도", selection: $state.buddyOpacity) {
                ForEach(AppState.buddyOpacities, id: \.self) { Text(verbatim: "\(Int($0 * 100))%").tag($0) }
            }
            Picker("자리", selection: $state.buddyCorner) {
                Text("Dock 오른쪽").tag(BuddyCorner.right)
                Text("Dock 왼쪽").tag(BuddyCorner.left)
            }
            if state.hasCustomBuddyPosition {
                Text("드래그해 옮긴 자리를 쓰는 중이에요")
                Button("Dock 친구 위치 초기화") { state.resetBuddyPosition() }
            }
            Divider()
            Toggle("키우기 (밥·똥)", isOn: $state.buddyNurture)
            if state.buddyNurture {
                if let n = state.nurtureStatus {
                    if n.hunger == .starving {
                        Text("배고파해요! 밥그릇을 눌러 주세요")
                    }
                    Text("밥 \(n.meals)개 · 포만감 \(Int(n.fullness.rounded(.up)))/100 · 똥 \(n.poops)개")
                    if n.tokensToNextMeal > 0 {
                        Text("다음 밥까지 \(n.tokensToNextMeal)타")
                    } else {
                        Text("밥그릇이 가득 찼어요")
                    }
                    Button("밥 주기") { state.feedBuddy() }
                        .disabled(n.meals == 0)
                }
                Text("타이핑하면 밥이 쌓여요. 밥그릇을 눌러 먹이고, 똥은 눌러 치워 주세요")
            }
            Divider()
            Text("친구가 두드리는 물건을 눌러 하나씩 켜 보세요")
            Text("친구를 오른쪽 클릭하면 바로 설정할 수 있어요")
            Divider()
            Menu("AI 에이전트 알림") {
                Text("에이전트가 일을 마치면 친구가 알려 줘요")
                Divider()
                switch state.claudeState {
                case .hooks(.connected):
                    Text("✓ Claude Code에 연결됨")
                    Button("Claude Code 연결 끊기…") { state.disconnectClaudeCode() }
                case .hooks(.partial):
                    Text("⚠️ Claude Code에 일부만 연결돼 있어요")
                    Button("Claude Code에 다시 연결하기…") { state.connectClaudeCode() }
                case .hooks(.notConnected):
                    Button("Claude Code에 연결하기…") { state.connectClaudeCode() }
                case .unreadable:
                    Text("⚠️ Claude Code 설정 파일을 읽지 못했어요")
                case .noClaude:
                    Text("Claude Code를 찾지 못했어요")
                }
                Button("훅 설정 복사 (직접 넣기)") { state.copyAgentHookSettings() }
                Button("설명 보기…") { NSWorkspace.shared.open(AppState.agentHelpPage) }
                Divider()
                Button("미리 보기: 작업 중") { state.previewAgentSignal(.working) }
                Button("미리 보기: 다 됐어요") { state.previewAgentSignal(.done) }
                Button("미리 보기: 확인 필요") { state.previewAgentSignal(.attention) }
            }
        }
        .disabled(!state.buddyEnabled)
    }

    private var diagnostics: some View {
        Menu("진단 정보") {
            Text(verbatim: "DockGuard \(AppUpdater.currentVersion)")
            Text("커서 감시: \(tapStateText)")
            Text("받은 이벤트 \(state.stats.events) · 막은 횟수 \(state.stats.blocks)")
            Text("탭 재활성화 \(state.stats.reenables) · 탭 재생성 \(state.stats.restarts)")
            Text("아래 끝 여백 \(state.edgeMargin.formatted())pt")
            Divider()
            Text("모니터")
            ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                Text(verbatim: "  \(display.uuid == state.targetUUID ? "● " : "○ ")\(state.displayNames[index])  \(Self.describe(display.bounds))")
            }
            Text("막는 구간")
            if state.edges.isEmpty {
                Text("  없음")
            }
            ForEach(Array(state.edges.enumerated()), id: \.offset) { _, edge in
                Text(verbatim: "  y \(Int(edge.edgeY)) · x \(Int(edge.minX)) ~ \(Int(edge.maxX))")
            }
            Divider()
            Text("Dock 위치: \(state.dockLocation ?? String(localized: "알 수 없음"))")
            if state.buddyEnabled {
                Text(verbatim: "Dock 친구: \(Self.describe(state.buddyDiagnostics.frame)) · Dock 막대: \(Self.describe(state.buddyDiagnostics.dockBar))")
                let rate = state.buddyDiagnostics.typingRate, peak = state.buddyDiagnostics.peakTypingRate
                Text("타이핑 빠르기: 초당 \(rate.formatted(.number.precision(.fractionLength(1))))타 · 최고 \(peak.formatted(.number.precision(.fractionLength(1))))타 (\(Int(peak * 60))타/분)")
                Text(KeyPressTap.isActive ? "키 입력: 누른 순간마다 (입력 모니터링 허용됨)" : "키 입력: 0.5초마다 묶어서 (입력 모니터링 권한 없음)")
                Text("빠름 초당 \(Int(BuddyBrain.fastRate))타 · 불꽃 초당 \(Int(BuddyBrain.blazingRate))타 (최근 \(Int(BuddyBrain.heatWindow))초 평균)")
            }
            if let result = state.lastMoveResult {
                Text("마지막 옮기기: \(result)")
            }
            Divider()
            Button("모니터 다시 읽기") { state.updateLayout() }
        }
    }

    private var tapStateText: String {
        switch state.tapState {
        case .running: String(localized: "동작 중")
        case .starting, .stopped:
            if !state.permissions.isTrusted { String(localized: "멈춤 (권한 없음)") }
            else if !state.enabled { String(localized: "꺼짐") }
            else if !state.dockOrientation.movesBetweenDisplays { String(localized: "쉬는 중 (Dock이 옆에 있음)") }
            else { String(localized: "시작 중…") }
        case .failed: String(localized: "시작 실패")
        }
    }

    private static func describe(_ r: CGRect?) -> String {
        guard let r else { return "-" }
        return describe(r)
    }

    private static func describe(_ r: CGRect) -> String {
        "(\(Int(r.minX)), \(Int(r.minY))) \(Int(r.width))×\(Int(r.height))"
    }
}
