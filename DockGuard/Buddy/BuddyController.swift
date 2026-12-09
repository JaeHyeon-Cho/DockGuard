import AppKit
import QuartzCore
import SwiftUI

/// Dock 친구 창을 만들고, 자리를 잡고, 없앤다.
/// 꺼져 있을 때는 창도 화면도 만들지 않는다 (PLAN.md 11.1).
@MainActor
final class BuddyController {
    static let baseSize = CGSize(width: 72, height: 72)

    private var panel: NSPanel?
    var isShown: Bool { panel != nil }

    /// 마지막으로 계산한 자리와 Dock 막대 (진단 정보용)
    private(set) var lastFrame: CGRect?
    private(set) var lastDockBar: CGRect?

    func show() {
        guard panel == nil else { return }
        let panel = BuddyPanel(contentRect: CGRect(origin: .zero, size: Self.baseSize))
        panel.contentView = BuddyLayerView(frame: CGRect(origin: .zero, size: Self.baseSize))
        self.panel = panel
        panel.orderFrontRegardless()
        Log.app.notice("Dock 친구 보임")
    }

    func hide() {
        guard let panel else { return }
        panel.orderOut(nil)
        panel.contentView = nil
        self.panel = nil
        Log.app.notice("Dock 친구 숨김")
    }

    /// 친구를 Dock이 있는 모니터(모르면 대상 모니터, 그것도 없으면 주 모니터)의 구석에 둔다.
    func reposition(displays: [DisplayInfo], dockIndex: Int?, targetIndex: Int?, orientation: DockOrientation, corner: BuddyCorner) {
        guard let panel else { return }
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

/// 친구 화면. 그림은 한 번만 이미지로 그려 두고, 움직임은 Core Animation에 맡긴다.
/// (SwiftUI로 매 프레임 다시 그리면 CPU를 13%나 씀 — 2026-12-10 측정)
private final class BuddyLayerView: NSView {
    private let artLayer = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        artLayer.frame = bounds
        artLayer.contentsGravity = .resizeAspect
        // 아래쪽을 기준으로 커졌다 작아지게 (바닥에 붙어 숨쉬기)
        artLayer.anchorPoint = CGPoint(x: 0.5, y: 0)
        artLayer.position = CGPoint(x: bounds.midX, y: 0)
        layer?.addSublayer(artLayer)
    }

    required init?(coder: NSCoder) { fatalError("코드로만 만든다") }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        render()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        render()
        startBreathing()
    }

    /// 지금 화면 배율에 맞춰 그림을 이미지로 한 번 그린다.
    private func render() {
        let scale = window?.backingScaleFactor ?? 2
        let renderer = ImageRenderer(content: BuddyArtwork().frame(width: bounds.width, height: bounds.height))
        renderer.scale = scale
        artLayer.contents = renderer.cgImage
        artLayer.contentsScale = scale
    }

    private func startBreathing() {
        guard window != nil, artLayer.animation(forKey: "breath") == nil else { return }
        let breath = CABasicAnimation(keyPath: "transform.scale.y")
        breath.fromValue = 1.0
        breath.toValue = 1.04
        breath.duration = 1.8
        breath.autoreverses = true
        breath.repeatCount = .infinity
        breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        artLayer.add(breath, forKey: "breath")
    }
}
