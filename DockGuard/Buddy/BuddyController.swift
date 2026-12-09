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
    var isShown: Bool { panel != nil }

    /// 기분: 켜져 있을 때만 0.1초마다 입력 횟수를 읽어 정한다 (타이핑에 바로 반응하게).
    static let tickInterval: TimeInterval = 0.1
    private var brain = BuddyBrain(now: Date())
    private var activity = ActivityMonitor()
    private var timer: Timer?
    var mood: BuddyMood { brain.mood }

    /// 드래그하는 동안에는 자리 다시 잡기·기분 그림 바꾸기를 하지 않는다.
    private var isDragging = false
    /// 사용자가 드래그해서 놓은 자리 (Cocoa 좌표의 왼쪽 아래 점). 받은 쪽이 저장한다.
    var onMoved: ((CGPoint) -> Void)?

    /// 마지막으로 계산한 자리와 Dock 막대 (진단 정보용)
    private(set) var lastFrame: CGRect?
    private(set) var lastDockBar: CGRect?

    func show() {
        guard panel == nil else { return }
        let panel = BuddyPanel(contentRect: CGRect(origin: .zero, size: Self.baseSize))
        let view = BuddyLayerView(frame: CGRect(origin: .zero, size: Self.baseSize))
        view.onClick = { [weak self] in self?.poke() }
        view.onDragBegan = { [weak self] in self?.dragBegan() }
        view.onDragEnded = { [weak self] origin in self?.dragEnded(at: origin) }
        panel.contentView = view
        self.panel = panel
        self.view = view
        brain = BuddyBrain(now: Date())
        activity = ActivityMonitor()
        view.apply(mood: brain.mood, heat: brain.heat)
        panel.orderFrontRegardless()
        timer = Timer.scheduledTimer(withTimeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        Log.app.notice("Dock 친구 보임")
    }

    func hide() {
        guard let panel else { return }
        timer?.invalidate()
        timer = nil
        panel.orderOut(nil)
        panel.contentView = nil
        self.panel = nil
        self.view = nil
        Log.app.notice("Dock 친구 숨김")
    }

    /// 친구를 Dock이 있는 모니터(모르면 대상 모니터, 그것도 없으면 주 모니터)의 구석에 둔다.
    /// - Parameter customOrigin: 사용자가 드래그해 놓은 자리. 있으면 Dock 옆 대신 그 자리(화면 안으로 맞춤).
    func reposition(displays: [DisplayInfo], dockIndex: Int?, targetIndex: Int?, orientation: DockOrientation, corner: BuddyCorner, customOrigin: CGPoint? = nil) {
        guard let panel, !isDragging else { return }
        if let customOrigin,
           let frame = BuddyPlacement.fitted(CGRect(origin: customOrigin, size: Self.baseSize), into: NSScreen.screens.map(\.frame)) {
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
            orientation: orientation, corner: corner, size: Self.baseSize
        )
        lastDockBar = dockBar
        guard frame != lastFrame else { return }
        lastFrame = frame
        panel.setFrame(frame, display: true)
        Log.app.notice("Dock 친구 자리: \(String(describing: frame), privacy: .public) · Dock 막대: \(dockBar.map { String(describing: $0) } ?? "모름", privacy: .public)")
    }

    private func tick() {
        let (keys, clicks) = activity.read()
        let changed = brain.update(keys: keys, clicks: clicks, now: Date())
        guard !isDragging else { return }   // 들려 있는 동안은 놀란 얼굴 그대로
        if changed {
            view?.apply(mood: brain.mood, heat: brain.heat)
        }
        // 타이핑 중에는 0.1초마다 앞발로 한 번 내려침 (그사이 여러 키를 눌러도 한 번)
        if keys > 0, brain.mood == .excited { view?.strike() }
    }

    private func dragBegan() {
        isDragging = true
        view?.apply(mood: .surprised, heat: .normal)
    }

    private func dragEnded(at origin: CGPoint) {
        isDragging = false
        if let panel, let fitted = BuddyPlacement.fitted(CGRect(origin: origin, size: Self.baseSize), into: NSScreen.screens.map(\.frame)) {
            panel.setFrame(fitted, display: true)
            lastFrame = fitted
            onMoved?(fitted.origin)
            Log.app.notice("Dock 친구 옮김: \(String(describing: fitted), privacy: .public)")
        }
        view?.apply(mood: brain.mood, heat: brain.heat)
    }

    /// 친구를 클릭함
    private func poke() {
        if brain.poke(now: Date()) { view?.apply(mood: brain.mood, heat: brain.heat) }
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
    private let flames = CALayer(), head = CALayer(), keyboard = CALayer(), hotKeys = CALayer()
    private let keyLight = [CALayer(), CALayer()]   // [왼쪽, 오른쪽]
    private let paws = [CALayer(), CALayer()]
    private let speedLines = [CALayer(), CALayer()]
    private var sparks: [CATextLayer] = []
    private var nextSpark = 0
    private var nextLeft = true

    private var mood: BuddyMood = .idle
    private var heat: BuddyHeat = .normal
    private var images: [BuddyPart: CGImage] = [:]
    var onClick: (() -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragEnded: ((CGPoint) -> Void)?
    /// 누른 순간의 마우스·창 위치 (화면 좌표)
    private var press: (mouse: CGPoint, origin: CGPoint)?
    private var dragging = false
    /// 이만큼 넘게 움직이면 클릭이 아니라 드래그
    private static let dragThreshold: CGFloat = 3

    private var u: CGFloat { bounds.width / 96 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        for l in [flames, head, keyboard, hotKeys] + keyLight + paws + speedLines {
            l.frame = bounds
            l.contentsGravity = .resizeAspect
            layer?.addSublayer(l)
        }
        // 머리는 아래쪽 기준으로 숨쉬기
        head.anchorPoint = CGPoint(x: 0.5, y: 0)
        head.position = CGPoint(x: bounds.midX, y: 0)
        for _ in 0..<8 {
            let t = CATextLayer()
            t.alignmentMode = .center
            t.opacity = 0
            t.frame = CGRect(x: 0, y: 0, width: 20 * u, height: 14 * u)
            layer?.addSublayer(t)
            sparks.append(t)
        }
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
            onClick?()
        }
        press = nil
        dragging = false
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        images.removeAll()   // 화면 배율이 바뀌면 다시 그린다
        loadImages()
        apply(mood: mood, heat: heat)
    }

    private var scale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    private func image(_ part: BuddyPart) -> CGImage? {
        if let cached = images[part] { return cached }
        let renderer = ImageRenderer(content: BuddyArtwork(part: part).frame(width: bounds.width, height: bounds.height))
        renderer.scale = scale
        let image = renderer.cgImage
        images[part] = image
        return image
    }

    private func loadImages() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        keyboard.contents = image(.keyboard)
        for i in 0..<2 {
            keyLight[i].contents = image(.keyLight(left: i == 0))
            keyLight[i].opacity = 0
            paws[i].contents = image(.paw(left: i == 0))
            speedLines[i].contents = image(.speedLines(left: i == 0))
        }
        for l in [flames, head, keyboard, hotKeys] + keyLight + paws + speedLines { l.contentsScale = scale }
        for t in sparks { t.contentsScale = scale }
        CATransaction.commit()
    }

    private func face(for mood: BuddyMood, heat: BuddyHeat) -> BuddyFace {
        switch mood {
        case .idle: .normal
        case .sleepy: .sleepy
        case .surprised: .surprised
        case .excited: heat == .blazing ? .intense : heat == .fast ? .focused : .normal
        }
    }

    /// 기분·타이핑 세기에 맞는 그림과 움직임으로 바꾼다.
    func apply(mood: BuddyMood, heat: BuddyHeat) {
        let moodChanged = mood != self.mood
        self.mood = mood
        self.heat = heat

        CATransaction.begin(); CATransaction.setDisableActions(true)
        head.contents = image(.head(face(for: mood, heat: heat)))
        if moodChanged { head.removeAllAnimations() }

        // 폭발: 불꽃과 키보드 불빛을 두 장씩 번갈아
        let blazing = mood == .excited && heat == .blazing
        flames.isHidden = !blazing
        hotKeys.isHidden = !blazing
        if blazing {
            if flames.animation(forKey: "flicker") == nil {
                flames.add(flipping([image(.flames(frame: 0)), image(.flames(frame: 1))], period: 0.24), forKey: "flicker")
                hotKeys.add(flipping([image(.hotKeys(frame: 0)), image(.hotKeys(frame: 1))], period: 0.3), forKey: "flicker")
            }
        } else {
            flames.removeAllAnimations(); hotKeys.removeAllAnimations()
        }

        // 빠름 이상이 아니면 속도선 숨김
        if !(mood == .excited && heat >= .fast) { speedLines.forEach { $0.opacity = 0 } }
        // 타이핑이 아니면 두 발 모두 키보드 위로
        if mood != .excited { paws.forEach { $0.transform = CATransform3DIdentity } }
        CATransaction.commit()

        guard moodChanged else { return }
        switch mood {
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
    func strike() {
        let i = nextLeft ? 0 : 1, other = 1 - i
        nextLeft.toggle()

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.06)
        paws[i].transform = CATransform3DIdentity                                         // 내려침
        paws[other].transform = CATransform3DMakeTranslation(0, BuddyGeometry.pawLift * u, 0)  // 다른 발은 듦
        speedLines[i].opacity = 0
        speedLines[other].opacity = heat >= .fast ? 1 : 0
        CATransaction.commit()

        // 누른 키 불빛
        let flash = CABasicAnimation(keyPath: "opacity")
        flash.fromValue = 1; flash.toValue = 0; flash.duration = 0.18
        keyLight[i].add(flash, forKey: "flash")

        // 튀는 글자 (실제로 친 글자가 아니라 정해 둔 글자 — 앱은 무엇을 쳤는지 모른다)
        let spark = sparks[nextSpark]
        nextSpark = (nextSpark + 1) % sparks.count
        let pool: [String]
        switch heat {
        case .normal: pool = ["a", "s", "d", "f", "j", "k", "l", ";"]
        case .fast: pool = ["!", "j", "k", "?", "f", "!"]
        case .blazing: pool = ["✱", "!!", "💥", "!", "✱", "⚡︎"]
        }
        let side: CGFloat = i == 0 ? -1 : 1
        CATransaction.begin(); CATransaction.setDisableActions(true)
        spark.string = pool.randomElement()
        spark.font = NSFont.systemFont(ofSize: 9 * u, weight: .heavy)
        spark.fontSize = 9 * u
        spark.foregroundColor = heat == .blazing ? NSColor(red: 1, green: 0.42, blue: 0.18, alpha: 1).cgColor
                                                 : NSColor(red: 0.22, green: 0.15, blue: 0.12, alpha: 1).cgColor
        let x = bounds.midX + side * (BuddyGeometry.sparkX + CGFloat.random(in: -2...2)) * u
        spark.position = CGPoint(x: x, y: BuddyGeometry.sparkY * u)
        CATransaction.commit()
        let rise = CABasicAnimation(keyPath: "position.y")
        rise.fromValue = BuddyGeometry.sparkY * u
        rise.toValue = (BuddyGeometry.sparkY + 34) * u
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1; fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [rise, fade]
        group.duration = heat == .blazing ? 0.5 : 0.7
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        spark.add(group, forKey: "spark")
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
