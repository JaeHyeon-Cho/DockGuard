import AppKit
import QuartzCore
import SwiftUI

/// Dock 친구 창을 만들고, 자리를 잡고, 없앤다.
/// 꺼져 있을 때는 창도 화면도 만들지 않는다 (PLAN.md 11.1).
@MainActor
final class BuddyController {
    /// 글자·불꽃이 튈 자리까지 포함한 크기 (그림은 96pt 기준)
    static let baseSize = CGSize(width: 96, height: 96)

    private var panel: NSPanel?
    private var view: BuddyLayerView?
    /// 크기 배율 (설정 ▸ Dock 친구 ▸ 크기)
    private(set) var sizeScale: CGFloat = 1
    private var opacity: CGFloat = 1
    /// 창 크기. 키우기를 켜면 밥그릇·똥 자리만큼 가로로 넓다 (PLAN.md 18.4).
    var size: CGSize {
        let base = nurtureEnabled ? NurtureLayout.size : Self.baseSize
        return CGSize(width: base.width * sizeScale, height: base.height * sizeScale)
    }
    /// 지금 펫 (설정 ▸ Dock 친구 ▸ 종류)
    private(set) var character: any BuddyCharacter = BuddyCharacters.defaultCharacter
    /// 앞발로 두드리는 물건 (키보드·피아노·드럼·다다미)
    private(set) var prop: any BuddyProp = BuddyProps.defaultProp
    /// 펫을 오른쪽 클릭(또는 control-클릭)하면 띄울 메뉴. 앱 상태(`AppState`)가 만든다.
    var contextMenu: (() -> NSMenu?)?
    var isShown: Bool { panel != nil }

    /// 기분: 켜져 있을 때만 `tickInterval`마다 입력 횟수를 읽어 정한다 (타이핑에 바로 반응하게).
    /// 입력 횟수를 읽는 간격. 키 하나하나에 앞발이 맞춰 움직이게 짧게 (2026-12-10 사용자 요청으로 0.1 → 1/30 → 1/60초)
    static let tickInterval: TimeInterval = 1.0 / 60
    /// 한 번에 여러 키가 들어오면 다음 확인들에 나눠 치는데, 이보다 많이 밀리면 버린다 (늦게 따라오지 않게)
    static let maxPendingStrikes = 3
    private var pendingStrikes = 0
    private var brain = BuddyBrain(now: Date())
    private var activity = ActivityMonitor()
    private var timer: Timer?
    var mood: BuddyMood { brain.mood }
    /// 진단 정보용: 지금 타이핑 빠르기와, 켠 뒤 가장 빨랐던 빠르기 (초당 키 입력)
    var typingRate: Double { brain.typingRate }
    private(set) var peakTypingRate: Double = 0
    /// 말풍선 한마디 차례 (같은 말이 연달아 나오지 않게)
    private var lineIndex = Int.random(in: 0..<100)

    /// ③ 키캡 뽁뽁이 · ⑦ 에이전트 알림 (PLAN.md 13)
    private var keyPad = KeyPad()
    private var agent = AgentWatch()
    private var sticky = StickyBubble()
    /// 쉬는 동안(화면 잠금 등) 받은 마지막 신호. 다시 움직일 때 보여 준다.
    private var pendingSignal: BuddySignal?

    // MARK: 키우기 상태 (PLAN.md 18)

    static let nurtureKey = "buddyNurtureState"
    /// 키우기 켜짐 (설정 ▸ Dock 친구 ▸ 키우기). 꺼져 있으면 토큰·배고픔 모두 멈춘다.
    private(set) var nurtureEnabled = false
    /// 밥·포만감·똥. 모든 펫이 함께 쓰고 앱을 껐다 켜도 이어진다.
    private(set) var nurture = BuddyNurture.decoded(UserDefaults.standard.data(forKey: BuddyController.nurtureKey))
    /// 메뉴에 보일 상태가 바뀌었을 때 (1초에 한 번 정도, 먹이기·치우기 때 바로)
    var onNurtureChanged: ((BuddyNurture) -> Void)?
    private var overlay: NurtureLayerView?
    /// 마지막으로 깨어 있는 시간을 넘긴 때. 쉬었다 다시 움직이면 nil (쉬는 동안은 배가 꺼지지 않게).
    private var lastNurtureStep: Date?
    private var nextNag = Date().addingTimeInterval(60)
    private var lastSaved = Date()
    /// 굶었을 때 앞발이 느리게: 마지막으로 친 때
    private var lastStrike = Date.distantPast
    /// 굶었을 때 앞발 사이 최소 간격
    static let starvingStrikeInterval: TimeInterval = 0.22
    private var starving: Bool { nurtureEnabled && nurture.hunger == .starving }
    /// 굶으면 빠름·불꽃으로 올라가지 않는다
    private var shownHeat: BuddyHeat { starving ? .normal : brain.heat }

    /// 드래그하는 동안에는 자리 다시 잡기·기분 그림 바꾸기를 하지 않는다.
    private var isDragging = false
    /// 사용자가 드래그해서 놓은 자리 (Cocoa 좌표의 왼쪽 아래 점). 받은 쪽이 저장한다.
    var onMoved: ((CGPoint) -> Void)?

    /// 쉬는 이유. 하나라도 있으면 입력 확인·움직임을 멈추고, 전체 화면이면 숨기기까지 한다.
    enum PauseReason: String { case locked, screensAsleep, systemAsleep, fullScreen }
    private(set) var pauseReasons: Set<PauseReason> = []
    var isPaused: Bool { !pauseReasons.isEmpty }
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    /// 마지막으로 계산한 자리와 Dock 막대 (진단 정보용)
    private(set) var lastFrame: CGRect?
    private(set) var lastDockBar: CGRect?

    func show() {
        guard panel == nil else { return }
        let panel = BuddyPanel(contentRect: CGRect(origin: .zero, size: size))
        let petFrame = CGRect(x: nurtureEnabled ? NurtureLayout.side * sizeScale : 0, y: 0,
                              width: Self.baseSize.width * sizeScale, height: Self.baseSize.height * sizeScale)
        let view = BuddyLayerView(frame: petFrame, character: character, prop: prop)
        view.onClick = { [weak self] in self?.poke() }
        view.onPadClick = { [weak self] index in self?.pressPad(index) }
        view.menuProvider = { [weak self] in self?.contextMenu?() }
        view.onDragBegan = { [weak self] in self?.dragBegan() }
        view.onDragEnded = { [weak self] origin in self?.dragEnded(at: origin) }
        if nurtureEnabled {
            // 넓은 창: 가운데 펫, 그 위에 밥그릇·똥 (밥그릇·똥 자리가 아닌 클릭은 펫으로 통과)
            let container = BuddyContainerView(frame: CGRect(origin: .zero, size: size))
            container.addSubview(view)
            let overlay = NurtureLayerView(frame: container.bounds)
            overlay.onBowl = { [weak self] in self?.feed() }
            overlay.onPoop = { [weak self] in self?.clean() }
            container.addSubview(overlay)
            overlay.update(nurture)
            panel.contentView = container
            self.overlay = overlay
        } else {
            panel.contentView = view
        }
        panel.alphaValue = opacity
        self.panel = panel
        self.view = view
        brain = BuddyBrain(now: Date())
        KeyPressTap.start()   // 입력 모니터링 권한이 있을 때만 (없으면 누적 횟수로 봄)
        activity = ActivityMonitor()
        keyPad = KeyPad(count: prop.padCount)
        sticky = StickyBubble()
        lastNurtureStep = nil
        nextNag = Date().addingTimeInterval(60)
        view.apply(mood: brain.mood, heat: shownHeat, hungry: starving)
        view.setThinking(agent.isWorking)
        pauseReasons = []
        panel.orderFrontRegardless()
        startTimer()
        observeSystem()
        checkFullScreen()
        Log.app.notice("Dock 친구 보임")
    }

    /// 크기·투명도를 바꾼다. 크기가 바뀌면 그림을 새 크기로 다시 그리려고 창을 새로 만든다.
    func setAppearance(scale: CGFloat, opacity: CGFloat) {
        self.opacity = opacity
        panel?.alphaValue = opacity
        guard scale != sizeScale else { return }
        sizeScale = scale
        lastFrame = nil
        if panel != nil {
            hide()
            show()
        }
    }

    /// 펫을 바꾼다. 그림을 새 펫으로 다시 그리려고 창을 새로 만든다 (자리는 그대로).
    func setCharacter(_ new: any BuddyCharacter) {
        guard new.id != character.id else { return }
        character = new
        if panel != nil {
            let frame = lastFrame
            hide()
            show()
            if let frame { panel?.setFrame(frame, display: true) }
        }
    }

    /// 두드리는 물건을 바꾼다. 펫 바꾸기처럼 창을 새로 만든다 (자리는 그대로).
    func setProp(_ new: any BuddyProp) {
        guard new.id != prop.id else { return }
        prop = new
        if panel != nil {
            let frame = lastFrame
            hide()
            show()
            if let frame { panel?.setFrame(frame, display: true) }
        }
    }

    func hide() {
        guard let panel else { return }
        timer?.invalidate()
        timer = nil
        for (center, token) in observers { center.removeObserver(token) }
        observers = []
        panel.orderOut(nil)
        panel.contentView = nil
        self.panel = nil
        self.view = nil
        self.overlay = nil
        if nurtureEnabled { saveNurture() }
        KeyPressTap.stop()   // 친구가 꺼져 있을 때는 키 입력을 받지 않는다
        Log.app.notice("Dock 친구 숨김")
    }

    /// 키우기를 켜고 끈다. 창 크기가 바뀌므로 창을 새로 만든다 (자리는 부르는 쪽이 다시 잡음).
    func setNurture(enabled: Bool) {
        guard enabled != nurtureEnabled else { return }
        nurtureEnabled = enabled
        lastFrame = nil
        onNurtureChanged?(nurture)
        if panel != nil {
            hide()
            show()
        }
        Log.app.notice("Dock 친구 키우기 \(enabled ? "켬" : "끔", privacy: .public)")
    }

    /// 친구를 Dock이 있는 모니터(모르면 대상 모니터, 그것도 없으면 주 모니터)의 구석에 둔다.
    /// - Parameter customOrigin: 사용자가 드래그해 놓은 자리. 있으면 Dock 옆 대신 그 자리(화면 안으로 맞춤).
    func reposition(displays: [DisplayInfo], dockIndex: Int?, targetIndex: Int?, orientation: DockOrientation, corner: BuddyCorner, customOrigin: CGPoint? = nil) {
        guard let panel, !isDragging else { return }
        if let customOrigin,
           let frame = BuddyPlacement.fitted(CGRect(origin: customOrigin, size: size), into: NSScreen.screens.map(\.frame)) {
            lastDockBar = nil
            guard frame != lastFrame else { return }
            lastFrame = frame
            panel.setFrame(frame, display: true)
            return
        }
        let index = dockIndex ?? targetIndex ?? displays.firstIndex(where: \.isMain)
        guard let index, displays.indices.contains(index),
              let screen = NSScreen.screens.first(where: { screenNumber($0) == displays[index].id }),
              let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero })
        else { return }

        let dockBar = DockLocator.dockBarFrame().map { BuddyPlacement.cocoaRect(fromCG: $0, primaryHeight: primary.frame.height) }
        let frame = BuddyPlacement.frame(
            screen: screen.frame, visible: screen.visibleFrame, dockBar: dockBar,
            orientation: orientation, corner: corner, size: size
        )
        lastDockBar = dockBar
        guard frame != lastFrame else { return }
        lastFrame = frame
        panel.setFrame(frame, display: true)
        Log.app.notice("Dock 친구 자리: \(String(describing: frame), privacy: .public) · Dock 막대: \(dockBar.map { String(describing: $0) } ?? "모름", privacy: .public)")
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    // MARK: 쉬기 (화면 잠금·화면 꺼짐·잠자기·전체 화면)

    private func observeSystem() {
        let ws = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func on(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor (BuddyController) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { action(self) } }
            }
            observers.append((center, token))
        }
        on(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.setPaused(.locked, true) }
        on(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.setPaused(.locked, false) }
        on(ws, NSWorkspace.screensDidSleepNotification) { $0.setPaused(.screensAsleep, true) }
        on(ws, NSWorkspace.screensDidWakeNotification) { $0.setPaused(.screensAsleep, false) }
        on(ws, NSWorkspace.willSleepNotification) { $0.setPaused(.systemAsleep, true) }
        on(ws, NSWorkspace.didWakeNotification) { $0.setPaused(.systemAsleep, false) }
        // 전체 화면은 앱·Space가 바뀔 때 바로, 그리고 AppState가 2초마다 checkFullScreen()으로 확인
        on(ws, NSWorkspace.activeSpaceDidChangeNotification) { $0.checkFullScreen() }
        on(ws, NSWorkspace.didActivateApplicationNotification) { $0.checkFullScreen() }
    }

    /// 친구가 있는 화면에 다른 앱이 전체 화면으로 떠 있으면 숨기고 쉰다.
    func checkFullScreen() {
        guard let panel, !isDragging else { return }
        let center = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main,
              let id = screenNumber(screen)
        else { return }
        let full = FullScreenDetector.isFullScreen(FullScreenDetector.currentWindows(), on: CGDisplayBounds(id),
                                                   ownPID: ProcessInfo.processInfo.processIdentifier)
        setPaused(.fullScreen, full)
    }

    private func setPaused(_ reason: PauseReason, _ on: Bool) {
        guard let panel else { return }
        let wasPaused = isPaused, wasHidden = pauseReasons.contains(.fullScreen)
        if on { pauseReasons.insert(reason) } else { pauseReasons.remove(reason) }

        let hidden = pauseReasons.contains(.fullScreen)
        if hidden != wasHidden {
            if hidden { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        }
        guard isPaused != wasPaused else { return }
        lastNurtureStep = nil   // 쉬는 동안은 배가 꺼지지 않는다
        if isPaused {
            timer?.invalidate()
            timer = nil
            view?.pauseAnimations()
            if nurtureEnabled { saveNurture() }
        } else {
            // 쉬는 동안 쌓인 입력 횟수는 반응하지 않게 새로 센다
            activity = ActivityMonitor()
            brain = BuddyBrain(now: Date())
            view?.resumeAnimations()
            refresh()
            startTimer()
            if let signal = pendingSignal {
                pendingSignal = nil
                receive(signal)
            }
        }
        Log.app.notice("Dock 친구 \(self.isPaused ? "쉼" : "다시 움직임", privacy: .public) (\(self.pauseReasons.map(\.rawValue).sorted().joined(separator: ","), privacy: .public))")
    }

    /// 키를 누른 순간을 받고 있는지 (진단 정보용)
    var isKeyTapActive: Bool { KeyPressTap.isActive }
    private var ticksSinceTapCheck = 0

    private func tick() {
        // 나중에 권한을 줬으면(또는 탭이 꺼졌으면) 2초마다 다시 켜 본다
        ticksSinceTapCheck += 1
        if ticksSinceTapCheck >= 120 {
            ticksSinceTapCheck = 0
            if !KeyPressTap.isActive { KeyPressTap.start() }
        }
        let (keys, clicks) = activity.read()
        let now = Date()
        let changed = brain.update(keys: keys, clicks: clicks, now: now)
        if nurtureEnabled { stepNurture(keys: keys, now: now) }
        if sticky.shouldDismiss(input: keys > 0 || clicks > 0, now: now) { view?.hideBubble() }
        if keyPad.expireIfIdle(now: now) { view?.clearKeys() }
        if agent.expire(now: now) { view?.setThinking(false) }
        peakTypingRate = max(peakTypingRate, brain.typingRate)
        guard !isDragging else { return }   // 들려 있는 동안은 놀란 얼굴 그대로
        if changed { refresh() }
        // 키 하나에 앞발 한 번. 한 번의 확인(1/60초) 사이에 여러 키가 들어오면 다음 확인들에 나눠 친다.
        // 굶었을 때는 힘이 없어 느리게: 밀린 건 버리고, 최소 간격을 둔다.
        guard brain.mood == .excited else { pendingStrikes = 0; return }
        pendingStrikes = min(pendingStrikes + keys, starving ? 1 : Self.maxPendingStrikes)
        if pendingStrikes > 0, !starving || now.timeIntervalSince(lastStrike) >= Self.starvingStrikeInterval {
            pendingStrikes -= 1
            lastStrike = now
            view?.strike()
        }
    }

    /// 지금 기분·세기·배고픔에 맞는 그림으로
    private func refresh() {
        view?.apply(mood: brain.mood, heat: shownHeat, hungry: starving)
    }

    // MARK: 키우기 (PLAN.md 18)

    /// 키 입력은 토큰으로, 깨어 있는 시간은 1초마다 넘긴다 (쉬는 동안은 tick이 돌지 않음).
    private func stepNurture(keys: Int, now: Date) {
        let wasStarving = nurture.hunger == .starving
        if keys > 0 {
            if nurture.addKeys(keys) > 0 {
                Log.app.notice("밥이 생김 (\(self.nurture.meals, privacy: .public)개)")
                overlay?.update(nurture)
                onNurtureChanged?(nurture)
                saveNurture()
            } else {
                overlay?.update(nurture)   // 진행 막대
            }
        }
        guard let last = lastNurtureStep else { lastNurtureStep = now; return }
        let elapsed = now.timeIntervalSince(last)
        guard elapsed >= 1 else { return }
        lastNurtureStep = now
        // 타이머가 늦게 돌았거나 잠깐 멈췄던 경우를 대비해 한 번에 넘기는 시간은 짧게
        if nurture.pass(awake: min(elapsed, 5)) > 0 {
            overlay?.update(nurture, newPoop: true)
            saveNurture()
        }
        if (nurture.hunger == .starving) != wasStarving {
            Log.app.notice("Dock 친구 \(self.starving ? "배고픔" : "배고픔 풀림", privacy: .public)")
            refresh()
        }
        onNurtureChanged?(nurture)
        if now >= nextNag {
            if let event = nurture.nagEvent, !sticky.isShown, !isDragging {
                say(event)
                nextNag = now.addingTimeInterval(BuddyNurture.nagInterval(event))
            } else {
                nextNag = now.addingTimeInterval(60)
            }
        }
        if now.timeIntervalSince(lastSaved) >= 60 { saveNurture() }
    }

    /// 밥그릇을 누름 (또는 메뉴의 밥 주기) → 냠냠. 밥이 없으면 그릇만 흔들.
    func feed() {
        guard nurtureEnabled, panel != nil, !isPaused else { return }
        sticky.dismiss()
        let wasStarving = starving
        if nurture.feed() {
            view?.eat()
            say(.fed)
            overlay?.update(nurture)
            if wasStarving { refresh() }
            saveNurture()
            onNurtureChanged?(nurture)
            Log.app.notice("밥 줌 (남은 밥 \(self.nurture.meals, privacy: .public)개 · 포만감 \(Int(self.nurture.fullness), privacy: .public))")
        } else {
            say(.noFood)
            overlay?.shakeBowl()
        }
    }

    /// 똥을 누름 → 치움
    private func clean() {
        guard nurture.clean() else { return }
        sticky.dismiss()
        overlay?.cleanAway(index: nurture.poops)
        overlay?.update(nurture)
        say(.cleaned)
        saveNurture()
        onNurtureChanged?(nurture)
    }

    private func say(_ event: BuddyNurtureEvent) {
        let lines = character.nurtureLines(event)
        guard !lines.isEmpty else { return }
        lineIndex += 1
        view?.say(lines[lineIndex % lines.count], duration: 2.6)
    }

    private func saveNurture() {
        UserDefaults.standard.set(nurture.encoded(), forKey: Self.nurtureKey)
        lastSaved = Date()
    }

    private func dragBegan() {
        isDragging = true
        view?.apply(mood: .surprised, heat: .normal, hungry: false)
    }

    private func dragEnded(at origin: CGPoint) {
        isDragging = false
        if let panel, let fitted = BuddyPlacement.fitted(CGRect(origin: origin, size: size), into: NSScreen.screens.map(\.frame)) {
            panel.setFrame(fitted, display: true)
            lastFrame = fitted
            onMoved?(fitted.origin)
            Log.app.notice("Dock 친구 옮김: \(String(describing: fitted), privacy: .public)")
        }
        refresh()
    }

    /// ③ 물건의 자리(키·북·다다미 칸)를 클릭함 → 그쪽 앞발이 내려치고 자리에 불이 켜짐. 다 켜면 축하.
    private func pressPad(_ index: Int) {
        let result = keyPad.press(index, now: Date())
        view?.pressPad(index, result: result)
        if result == .completed {
            sticky.dismiss()
            view?.say(character.keyPadCompletedLine, duration: 2.6)
            view?.hop(times: 2)
        }
    }

    // MARK: ⑦ AI 에이전트 알림

    /// `dockguard://buddy/…` 신호를 받는다. 쉬는 중이면 기억해 두었다가 다시 움직일 때 보여 준다.
    func receive(_ signal: BuddySignal) {
        guard panel != nil else { return }
        if agent.receive(signal, now: Date()) { view?.setThinking(agent.isWorking) }
        if isPaused {
            if signal != .working { pendingSignal = signal }
            return
        }
        if signal == .done { pendingSignal = nil }
        guard let line = character.agentLine(signal) else { return }
        sticky.show(now: Date())
        view?.say(line, sticky: true)
        view?.hop(times: signal == .done ? 3 : 2)
    }

    /// 메뉴에서 한 일을 친구가 말로 알려 줌 (예: 설정을 복사했어요)
    func announce(_ text: String) {
        guard panel != nil, !isPaused else { return }
        view?.say(text, duration: 2.6)
    }

    /// 친구를 클릭함 → 놀라면서 클릭 직전 기분에 맞는 한마디
    private func poke() {
        sticky.dismiss()
        let (before, heat) = (brain.mood, brain.heat)
        if starving {
            say(.starving)   // 굶을 때는 쿡 찔러도 배고프다는 말만
        } else {
            lineIndex += 1
            view?.say(BuddyLines.line(for: character, mood: before, heat: heat, index: lineIndex))
        }
        if brain.poke(now: Date()) { refresh() }
    }

    private func screenNumber(_ screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

/// 테두리 없는 투명 창. 포커스를 가져가지 않고, 모든 Space에 보인다.
private final class BuddyPanel: NSPanel {
    init(contentRect: CGRect) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Dock 바로 위 레벨: Dock과 겹쳐도 가려지지 않게 (PLAN.md 11.4 실험 2에서 확인)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 친구 화면: 부품 레이어(불꽃·머리·키보드·키 불빛·앞발·속도선·튀는 글자)를 겹친다.
/// 부품 그림은 한 번씩만 이미지로 그리고, 움직임은 모두 Core Animation이 한다.
/// (SwiftUI로 매 프레임 다시 그리면 CPU를 13%나 씀 — 2026-12-10 측정)
private final class BuddyLayerView: NSView {
    private let flames = CALayer(), head = CALayer(), propLayer = CALayer(), propHot = CALayer()
    private let propHit = [CALayer(), CALayer()]   // [왼쪽, 오른쪽]
    private let paws = [CALayer(), CALayer()]
    private let speedLines = [CALayer(), CALayer()]
    private var sparks: [CATextLayer] = []
    private var nextSpark = 0
    private var nextLeft = true
    private let bubble = CALayer()
    private let bubbleText = CATextLayer()
    /// ③ 물건의 클릭 자리마다 불 켜지는 덮개 (평소엔 투명)
    private var padCaps: [CALayer] = []
    /// ⑦ 에이전트가 일하는 동안 머리 옆에 뜨는 생각 중 점 세 개
    private let thinking = CALayer()
    private var thinkingDots: [CALayer] = []

    private var mood: BuddyMood = .idle
    private var heat: BuddyHeat = .normal
    /// 굶음 (키우기): 배고픈 얼굴, 힘없이 느린 앞발, 글자도 덜 튐
    private var hungry = false
    private var images: [BuddyPart: CGImage] = [:]
    private let character: any BuddyCharacter
    private let prop: any BuddyProp
    private var geometry: BuddyGeometry { character.geometry }
    var onClick: (() -> Void)?
    /// 물건의 클릭 자리를 누름 (`BuddyProp.pads`의 번호)
    var onPadClick: ((Int) -> Void)?
    /// 오른쪽 클릭 메뉴
    var menuProvider: (() -> NSMenu?)?
    var onDragBegan: (() -> Void)?
    var onDragEnded: ((CGPoint) -> Void)?
    /// 누른 순간의 마우스·창 위치 (화면 좌표)
    private var press: (mouse: CGPoint, origin: CGPoint)?
    private var dragging = false
    /// 이만큼 넘게 움직이면 클릭이 아니라 드래그
    private static let dragThreshold: CGFloat = 3

    private var u: CGFloat { bounds.width / 96 }

    init(frame: CGRect, character: any BuddyCharacter, prop: any BuddyProp) {
        self.character = character
        self.prop = prop
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        for l in [flames, head, propLayer, propHot] + propHit + paws + speedLines {
            l.frame = bounds
            l.contentsGravity = .resizeAspect
            layer?.addSublayer(l)
        }
        // 머리는 아래쪽 기준으로 숨쉬기
        head.anchorPoint = CGPoint(x: 0.5, y: 0)
        head.position = CGPoint(x: bounds.midX, y: 0)
        // 말풍선: 머리 위 (평소엔 보이지 않음)
        bubble.backgroundColor = NSColor.white.withAlphaComponent(0.96).cgColor
        bubble.borderColor = NSColor(white: 0, alpha: 0.12).cgColor
        bubble.borderWidth = 1
        bubble.cornerRadius = 7 * u
        bubble.opacity = 0
        bubble.shadowOpacity = 0.15
        bubble.shadowRadius = 2
        bubble.shadowOffset = CGSize(width: 0, height: -1)
        bubbleText.alignmentMode = .center
        bubbleText.foregroundColor = NSColor(red: 0.22, green: 0.15, blue: 0.12, alpha: 1).cgColor
        bubble.addSublayer(bubbleText)
        for _ in 0..<8 {
            let t = CATextLayer()
            t.alignmentMode = .center
            t.opacity = 0
            t.frame = CGRect(x: 0, y: 0, width: 20 * u, height: 14 * u)
            layer?.addSublayer(t)
            sparks.append(t)
        }
        // 자리 덮개: 캔버스 전체 크기 그림을 겹치고, 자리 가운데를 기준점으로 해서 그 자리만 쑥 들어갔다 나오게
        let canvas = BuddyCanvas(size: frame.size)
        for r in prop.pads(canvas: canvas) {
            let cap = CALayer()
            cap.frame = bounds
            cap.contentsGravity = .resizeAspect
            cap.anchorPoint = CGPoint(x: r.midX / bounds.width, y: 1 - r.midY / bounds.height)
            cap.position = CGPoint(x: r.midX, y: bounds.height - r.midY)
            cap.opacity = 0
            layer?.insertSublayer(cap, above: propHot)
            padCaps.append(cap)
        }
        // 생각 중 점: 머리 오른쪽 위의 작은 말풍선
        thinking.frame = CGRect(x: bounds.midX + 16 * u, y: bounds.height - 30 * u, width: 22 * u, height: 10 * u)
        thinking.backgroundColor = NSColor.white.withAlphaComponent(0.95).cgColor
        thinking.cornerRadius = 5 * u
        thinking.borderColor = NSColor(white: 0, alpha: 0.12).cgColor
        thinking.borderWidth = 1
        thinking.isHidden = true
        for i in 0..<3 {
            let dot = CALayer()
            dot.frame = CGRect(x: (4.5 + CGFloat(i) * 5) * u, y: 3.5 * u, width: 3 * u, height: 3 * u)
            dot.cornerRadius = 1.5 * u
            dot.backgroundColor = NSColor(red: 0.22, green: 0.15, blue: 0.12, alpha: 1).cgColor
            thinking.addSublayer(dot)
            thinkingDots.append(dot)
        }
        layer?.addSublayer(thinking)
        layer?.addSublayer(bubble)   // 맨 위
        loadImages()
    }

    required init?(coder: NSCoder) { fatalError("코드로만 만든다") }

    // 포커스 없는 창이라도 첫 클릭을 받는다
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        press = (NSEvent.mouseLocation, window.frame.origin)
        dragging = false
    }

    /// 오른쪽 클릭·control-클릭: 펫 설정 메뉴 (AppKit이 알아서 띄운다)
    override func menu(for event: NSEvent) -> NSMenu? {
        press = nil
        dragging = false
        return menuProvider?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let press, let window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - press.mouse.x, dy = now.y - press.mouse.y
        if !dragging, hypot(dx, dy) > Self.dragThreshold {
            dragging = true
            onDragBegan?()
        }
        if dragging {
            window.setFrameOrigin(CGPoint(x: press.origin.x + dx, y: press.origin.y + dy))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if dragging, let window {
            onDragEnded?(window.frame.origin)
        } else {
            // 물건 위를 눌렀으면 그 자리, 아니면 친구를 쿡
            let p = convert(event.locationInWindow, from: nil)
            if let pad = prop.pad(at: CGPoint(x: p.x, y: bounds.height - p.y), canvas: BuddyCanvas(size: bounds.size)) {
                onPadClick?(pad)
            } else {
                onClick?()
            }
        }
        press = nil
        dragging = false
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        images.removeAll()   // 화면 배율이 바뀌면 다시 그린다
        loadImages()
        apply(mood: mood, heat: heat, hungry: hungry)
    }

    private var scale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    private func image(_ part: BuddyPart) -> CGImage? {
        if let cached = images[part] { return cached }
        let renderer = ImageRenderer(content: BuddyArtwork(part: part, character: character, prop: prop).frame(width: bounds.width, height: bounds.height))
        renderer.scale = scale
        let image = renderer.cgImage
        images[part] = image
        return image
    }

    private func loadImages() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        propLayer.contents = image(.prop)
        for (i, cap) in padCaps.enumerated() { cap.contents = image(.padLit(i)) }
        for i in 0..<2 {
            propHit[i].contents = image(.propHit(left: i == 0))
            propHit[i].opacity = 0
            paws[i].contents = image(.paw(left: i == 0))
            speedLines[i].contents = image(.speedLines(left: i == 0))
        }
        for l in [flames, head, propLayer, propHot] + propHit + paws + speedLines { l.contentsScale = scale }
        for t in sparks { t.contentsScale = scale }
        for l in padCaps + [thinking] + thinkingDots { l.contentsScale = scale }
        bubbleText.contentsScale = scale
        CATransaction.commit()
    }

    private func face(for mood: BuddyMood, heat: BuddyHeat) -> BuddyFace {
        if hungry, mood == .idle || mood == .excited { return .hungry }
        return switch mood {
        case .idle: .normal
        case .sleepy: .sleepy
        case .surprised: .surprised
        case .excited: heat == .blazing ? .intense : heat == .fast ? .focused : .normal
        }
    }

    /// 기분·타이핑 세기에 맞는 그림과 움직임으로 바꾼다.
    func apply(mood: BuddyMood, heat: BuddyHeat, hungry: Bool = false) {
        let moodChanged = mood != self.mood || hungry != self.hungry
        self.mood = mood
        self.heat = heat
        self.hungry = hungry

        CATransaction.begin(); CATransaction.setDisableActions(true)
        head.contents = image(.head(face(for: mood, heat: heat)))
        if moodChanged { head.removeAllAnimations() }

        // 폭발: 불꽃과 키보드 불빛을 두 장씩 번갈아
        let blazing = mood == .excited && heat == .blazing
        flames.isHidden = !blazing
        propHot.isHidden = !blazing
        if blazing {
            if flames.animation(forKey: "flicker") == nil {
                flames.add(flipping([image(.flames(frame: 0)), image(.flames(frame: 1))], period: 0.24), forKey: "flicker")
                propHot.add(flipping([image(.propHot(frame: 0)), image(.propHot(frame: 1))], period: 0.3), forKey: "flicker")
            }
        } else {
            flames.removeAllAnimations(); propHot.removeAllAnimations()
        }

        // 빠름 이상이 아니면 속도선 숨김
        // 속도선은 평소 숨김 — 빠를 때 앞발로 칠 때만 잠깐 보인다 (strike)
        speedLines.forEach { $0.opacity = 0 }
        // 타이핑이 아니면 두 발 모두 키보드 위로
        if mood != .excited { paws.forEach { $0.transform = CATransform3DIdentity } }
        CATransaction.commit()

        guard moodChanged else { return }
        switch mood {
        case .idle where hungry:
            head.add(breathing(duration: 2.8, amount: 0.02), forKey: "breath")   // 기운 없이 느린 숨
        case .idle:
            head.add(breathing(duration: 1.8, amount: 0.04), forKey: "breath")
            head.add(flipping([image(.head(.normal)), image(.head(.blink)), image(.head(.normal))], keyTimes: [0, 0.95, 0.975, 1], period: 4), forKey: "blink")
        case .sleepy:
            head.add(breathing(duration: 3.6, amount: 0.025), forKey: "breath")
        case .surprised:
            head.add(jump(height: 8 * u, duration: 0.3), forKey: "jump")
        case .excited:
            break   // 움직임은 strike()가 키 입력마다
        }
    }

    /// 키 입력 한 번: 앞발을 번갈아 내려치고, 키에 불이 들어오고, 글자가 튄다.
    /// - Parameter left: 어느 발로 칠지 (nil이면 번갈아)
    func strike(left: Bool? = nil) {
        let i = (left ?? nextLeft) ? 0 : 1, other = 1 - i
        nextLeft = i == 1

        // 키 하나에 앞발 한 번 "톡": 살짝 든 자리에서 바로 내려쳐 키에 닿고, 조금 튀었다가 제자리.
        // 닿는 순간이 키를 누른 순간이 되게 내려치기부터 시작한다 (2026-12-10 사용자 요청 "키보드와 싱크").
        // 두 발 모두 평소엔 키보드 위에 있고, 든 채로 남지 않는다.
        CATransaction.begin(); CATransaction.setDisableActions(true)
        paws[i].transform = CATransform3DIdentity
        paws[other].transform = CATransform3DIdentity
        speedLines.forEach { $0.opacity = 0 }
        CATransaction.commit()
        // 굶었을 때는 힘없이: 조금만 들고 천천히
        let lift = geometry.pawLift * u * (hungry ? 0.35 : 1)
        let tap = CAKeyframeAnimation(keyPath: "transform.translation.y")
        tap.values = [lift * 0.7, 0, lift * 0.3, 0]
        tap.keyTimes = [0, 0.22, 0.55, 1]
        tap.timingFunctions = [CAMediaTimingFunction(name: .easeIn), CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn)]
        tap.duration = hungry ? 0.3 : 0.15
        paws[i].add(tap, forKey: "tap")
        // 빠를 때는 친 발 옆에 속도선이 잠깐
        speedLines[other].removeAnimation(forKey: "flash")
        if heat >= .fast {
            let lines = CAKeyframeAnimation(keyPath: "opacity")
            lines.values = [1, 1, 0]
            lines.keyTimes = [0, 0.4, 1]
            lines.duration = 0.18
            speedLines[i].add(lines, forKey: "flash")
        }

        // 앞발 아래 번쩍임 (키 불빛, 북 울림, 먼지)
        let flash = CABasicAnimation(keyPath: "opacity")
        flash.fromValue = 1; flash.toValue = 0; flash.duration = 0.18
        propHit[i].add(flash, forKey: "flash")

        // 튀는 글자 (실제로 친 글자가 아니라 정해 둔 글자 — 앱은 무엇을 쳤는지 모른다). 굶으면 세 번에 한 번만.
        if hungry, Int.random(in: 0..<3) != 0 { return }
        let spark = sparks[nextSpark]
        nextSpark = (nextSpark + 1) % sparks.count
        let pool = prop.sparks(heat)
        let side: CGFloat = i == 0 ? -1 : 1
        CATransaction.begin(); CATransaction.setDisableActions(true)
        spark.string = pool.randomElement()
        spark.font = NSFont.systemFont(ofSize: 9 * u, weight: .heavy)
        spark.fontSize = 9 * u
        spark.foregroundColor = heat == .blazing ? NSColor(red: 1, green: 0.42, blue: 0.18, alpha: 1).cgColor
                                                 : NSColor(red: 0.22, green: 0.15, blue: 0.12, alpha: 1).cgColor
        let x = bounds.midX + side * (geometry.sparkX + CGFloat.random(in: -2...2)) * u
        spark.position = CGPoint(x: x, y: geometry.sparkY * u)
        CATransaction.commit()
        let rise = CABasicAnimation(keyPath: "position.y")
        rise.fromValue = geometry.sparkY * u
        rise.toValue = (geometry.sparkY + 34) * u
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1; fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [rise, fade]
        group.duration = heat == .blazing ? 0.5 : 0.7
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        spark.add(group, forKey: "spark")
    }

    // MARK: ③ 키캡 뽁뽁이

    /// 자리 하나를 누름: 그쪽 앞발이 치고, 자리가 쑥 들어갔다 나오며 불이 켜진 채로 남는다.
    func pressPad(_ index: Int, result: KeyPad.Press) {
        guard padCaps.indices.contains(index) else { return }
        let cap = padCaps[index]
        strike(left: prop.padIsLeft(index, canvas: BuddyCanvas(size: bounds.size)))   // 가운데보다 왼쪽이면 왼발
        // 타이핑 중이 아니면 잠깐 뒤 앞발을 키보드 위로 되돌림
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
            guard let self, self.mood != .excited else { return }
            CATransaction.begin(); CATransaction.setAnimationDuration(0.08)
            self.paws.forEach { $0.transform = CATransform3DIdentity }
            self.speedLines.forEach { $0.opacity = 0 }
            CATransaction.commit()
        }

        CATransaction.begin(); CATransaction.setDisableActions(true)
        cap.opacity = 1
        CATransaction.commit()
        let push = CAKeyframeAnimation(keyPath: "transform")
        push.values = [CATransform3DMakeScale(0.7, 0.6, 1), CATransform3DMakeScale(1.15, 1.15, 1), CATransform3DIdentity].map { NSValue(caTransform3D: $0) }
        push.keyTimes = [0, 0.45, 1]
        push.duration = 0.2
        cap.add(push, forKey: "push")

        if result == .completed { celebrate() }
    }

    /// 다 켰을 때: 자리들이 왼쪽부터 물결처럼 반짝인 뒤 모두 꺼진다.
    private func celebrate() {
        let now = layer.map { $0.convertTime(CACurrentMediaTime(), from: nil) } ?? CACurrentMediaTime()
        let canvas = BuddyCanvas(size: bounds.size)
        let pads = prop.pads(canvas: canvas)
        for (i, cap) in padCaps.enumerated() {
            let x = pads[i].midX / max(canvas.W, 1), y = pads[i].midY / max(canvas.H, 1)
            let wave = CAKeyframeAnimation(keyPath: "opacity")
            wave.values = [1, 0.2, 1, 1, 0]
            wave.keyTimes = [0, 0.15, 0.3, 0.8, 1]
            wave.duration = 1.1
            wave.beginTime = now + Double(x) * 0.25 + Double(y) * 0.1
            wave.fillMode = .backwards
            cap.add(wave, forKey: "wave")
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        padCaps.forEach { $0.opacity = 0 }
        CATransaction.commit()
        for k in 0..<4 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12 * Double(k)) { [weak self] in self?.strike() }
        }
    }

    /// 한동안 안 눌러서 켜진 자리를 모두 끈다 (천천히).
    func clearKeys() {
        CATransaction.begin(); CATransaction.setAnimationDuration(0.6)
        padCaps.forEach { $0.opacity = 0 }
        CATransaction.commit()
    }

    // MARK: ⑦ 에이전트 알림

    /// 에이전트가 일하는 동안: 머리 옆 점 세 개가 차례로 깜빡인다.
    func setThinking(_ on: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        thinking.isHidden = !on
        CATransaction.commit()
        for (i, dot) in thinkingDots.enumerated() {
            if on {
                let blink = CAKeyframeAnimation(keyPath: "opacity")
                blink.values = [0.25, 1, 0.25, 0.25]
                blink.keyTimes = [0, 0.2, 0.4, 1]
                blink.duration = 1.2
                blink.timeOffset = 1.2 - Double(i) * 0.2
                blink.repeatCount = .infinity
                dot.add(blink, forKey: "blink")
            } else {
                dot.removeAllAnimations()
            }
        }
    }

    /// 밥 먹기: 고개를 숙였다 들었다 세 번 (냠냠)
    func eat() {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.y")
        let d = -3.5 * u
        a.values = [0, d, 0, d, 0, d, 0]
        a.duration = 0.9
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        head.add(a, forKey: "eat")
    }

    /// 머리를 여러 번 콩콩 뛰게 한다 (알림·축하).
    func hop(times: Int) {
        let a = jump(height: 9 * u, duration: 0.32)
        a.repeatCount = Float(times)
        head.add(a, forKey: "hop")
    }

    /// 모든 움직임을 그 자리에서 멈춘다 (Core Animation 시간을 멈춤).
    func pauseAnimations() {
        guard let root = layer, root.speed != 0 else { return }
        let now = root.convertTime(CACurrentMediaTime(), from: nil)
        root.speed = 0
        root.timeOffset = now
    }

    func resumeAnimations() {
        guard let root = layer, root.speed == 0 else { return }
        let paused = root.timeOffset
        root.speed = 1
        root.timeOffset = 0
        root.beginTime = 0
        root.beginTime = root.convertTime(CACurrentMediaTime(), from: nil) - paused
    }

    /// 머리 위에 말풍선을 띄운다.
    /// - Parameters:
    ///   - duration: 보이는 시간 (기본 약 2초)
    ///   - sticky: true면 `hideBubble()`을 부를 때까지 띄워 둔다 (에이전트 "다 됐어요!")
    func say(_ text: String, duration: CFTimeInterval = 2.2, sticky: Bool = false) {
        let font = NSFont.systemFont(ofSize: 9.5 * u, weight: .semibold)
        let textSize = (text as NSString).size(withAttributes: [.font: font])
        let width = min(bounds.width - 2 * u, ceil(textSize.width) + 12 * u)
        let height = ceil(textSize.height) + 6 * u
        CATransaction.begin(); CATransaction.setDisableActions(true)
        bubble.frame = CGRect(x: bounds.midX - width / 2, y: bounds.height - height - 1 * u, width: width, height: height)
        bubbleText.frame = CGRect(x: 4 * u, y: (height - ceil(textSize.height)) / 2 - 0.5 * u, width: width - 8 * u, height: ceil(textSize.height) + 1)
        bubbleText.font = font
        bubbleText.fontSize = 9.5 * u
        bubbleText.string = text
        bubbleText.truncationMode = .end
        CATransaction.commit()

        bubble.removeAllAnimations()
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values = [0.7, 1.05, 1]
        pop.keyTimes = [0, 0.5, 1]
        pop.duration = 0.22
        bubble.add(pop, forKey: "pop")
        if sticky {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            bubble.opacity = 1
            CATransaction.commit()
            return
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        bubble.opacity = 0
        CATransaction.commit()
        let show = CAKeyframeAnimation(keyPath: "opacity")
        show.values = [0, 1, 1, 0]
        show.keyTimes = [0, NSNumber(value: 0.13 / duration), NSNumber(value: 1 - 0.33 / duration), 1]
        show.duration = duration
        bubble.add(show, forKey: "say")
    }

    /// 띄워 둔 말풍선을 천천히 닫는다.
    func hideBubble() {
        bubble.removeAnimation(forKey: "say")
        CATransaction.begin(); CATransaction.setAnimationDuration(0.3)
        bubble.opacity = 0
        CATransaction.commit()
    }

    private func breathing(duration: CFTimeInterval, amount: Double) -> CAAnimation {
        let a = CABasicAnimation(keyPath: "transform.scale.y")
        a.fromValue = 1.0; a.toValue = 1.0 + amount
        a.duration = duration; a.autoreverses = true; a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        return a
    }

    /// 그림을 번갈아 보여 주는 반복 애니메이션
    private func flipping(_ images: [CGImage?], keyTimes: [NSNumber]? = nil, period: CFTimeInterval) -> CAAnimation {
        let a = CAKeyframeAnimation(keyPath: "contents")
        a.values = images.map { $0 as Any }
        a.keyTimes = keyTimes ?? (0...images.count).map { NSNumber(value: Double($0) / Double(images.count)) }
        a.calculationMode = .discrete
        a.duration = period
        a.repeatCount = .infinity
        return a
    }

    private func jump(height: CGFloat, duration: CFTimeInterval) -> CAAnimation {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.y")
        a.values = [0, height, 0]
        a.keyTimes = [0, 0.4, 1]
        a.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeIn)]
        a.duration = duration
        return a
    }
}
