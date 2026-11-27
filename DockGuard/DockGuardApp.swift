import SwiftUI

@main
struct DockGuardApp: App {
    @State private var state = AppState()

    var body: some Scene {
        MenuBarExtra("DockGuard", systemImage: state.menuBarSymbol) {
            MenuContent(state: state)
        }
    }
}

struct MenuContent: View {
    @Bindable var state: AppState

    var body: some View {
        if let update = state.availableUpdate {
            Button("🎉 새 버전 \(update.version) 있음 — 받기…") { NSWorkspace.shared.open(update.page) }
            Divider()
        }
        problems

        Toggle("Dock 고정", isOn: $state.enabled)
        if state.enabled && !state.dockOrientation.movesBetweenDisplays {
            Text("Dock이 화면 옆에 있어서 막지 않아요 (옆에 있으면 모니터를 옮겨 다니지 않음)")
        }

        Picker("Dock 둘 모니터", selection: $state.targetUUID) {
            ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                Text(state.displayNames[index]).tag(Optional(display.uuid))
            }
        }

        Text("연결된 모니터 조합마다 따로 기억합니다 (예: 클램쉘일 때와 덮개를 열었을 때)")

        if state.isGuardNeeded {
            if state.isMovingDock {
                Text("Dock 옮기는 중… (마우스를 움직이지 마세요)")
            } else if state.isDockOffTarget {
                Text("⚠️ Dock이 지금 다른 모니터에 있어요")
            }
            Button("Dock을 대상 모니터로 옮기기") { state.moveDockToTarget() }
                .disabled(state.isMovingDock)
            Toggle("대상이 바뀌면 Dock 자동으로 옮기기", isOn: $state.autoMoveDock)
        }

        Divider()
        Toggle("단축키 \(HotKey.defaultLabel)로 Dock 고정 켜기/끄기", isOn: $state.hotKeyEnabled)
        if state.hotKeyFailed {
            Text("⚠️ \(HotKey.defaultLabel)를 다른 앱이 쓰고 있어 등록하지 못했어요")
        }
        Toggle("로그인 시 자동 실행", isOn: Binding(
            get: { state.loginItem.isEnabled || state.loginItem.needsApproval },
            set: { state.loginItem.setEnabled($0) }
        ))
        if state.loginItem.needsApproval {
            Text("⚠️ 시스템 설정 → 일반 → 로그인 항목에서 DockGuard를 허용해 주세요")
            Button("로그인 항목 설정 열기…") { state.loginItem.openSettings() }
        }
        if let error = state.loginItem.lastError {
            Text("⚠️ 자동 실행 설정 실패: \(error)")
        }

        Divider()
        Button("업데이트 확인…") { state.checkForUpdates() }
            .disabled(state.updateStatus == .checking)
        if let text = updateStatusText {
            Text(text)
        }
        Toggle("하루 한 번 자동으로 업데이트 확인", isOn: $state.autoCheckUpdates)

        Divider()
        diagnostics

        Divider()
        Button("DockGuard 종료") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// 지금 막기가 제대로 동작하지 않는 이유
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
    }

    private var diagnostics: some View {
        Menu("진단 정보") {
            Text("DockGuard \(UpdateChecker.currentVersion)")
            Text("커서 감시: \(tapStateText)")
            Text("받은 이벤트 \(state.stats.events) · 막은 횟수 \(state.stats.blocks)")
            Text("탭 재활성화 \(state.stats.reenables) · 탭 재생성 \(state.stats.restarts)")
            Text("아래 끝 여백 \(state.edgeMargin.formatted())pt")
            Divider()
            Text("모니터")
            ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                Text("  \(display.uuid == state.targetUUID ? "● " : "○ ")\(state.displayNames[index])  \(Self.describe(display.bounds))")
            }
            Text("막는 구간")
            if state.edges.isEmpty {
                Text("  없음")
            }
            ForEach(Array(state.edges.enumerated()), id: \.offset) { _, edge in
                Text("  y \(Int(edge.edgeY)) · x \(Int(edge.minX)) ~ \(Int(edge.maxX))")
            }
            Divider()
            Text("Dock 위치: \(state.dockLocation ?? "알 수 없음")")
            if let result = state.lastMoveResult {
                Text("마지막 옮기기: \(result)")
            }
            Divider()
            Button("모니터 다시 읽기") { state.updateLayout() }
        }
    }

    private var updateStatusText: String? {
        switch state.updateStatus {
        case .idle: nil
        case .checking: "확인 중…"
        case .result(.upToDate(let current)): "최신 버전이에요 (\(current))"
        case .result(.available(let version, _)): "새 버전 \(version) 있음 (맨 위에서 받기)"
        case .result(.failed(let reason)): "⚠️ 확인하지 못했어요: \(reason)"
        }
    }

    private var tapStateText: String {
        switch state.tapState {
        case .running: "동작 중"
        case .starting, .stopped:
            if !state.permissions.isTrusted { "멈춤 (권한 없음)" }
            else if !state.enabled { "꺼짐" }
            else if !state.dockOrientation.movesBetweenDisplays { "쉬는 중 (Dock이 옆에 있음)" }
            else { "시작 중…" }
        case .failed: "시작 실패"
        }
    }

    private static func describe(_ r: CGRect) -> String {
        "(\(Int(r.minX)), \(Int(r.minY))) \(Int(r.width))×\(Int(r.height))"
    }
}
