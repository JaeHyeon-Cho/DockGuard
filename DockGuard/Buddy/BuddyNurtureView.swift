import AppKit
import QuartzCore
import SwiftUI

/// 키우기를 켰을 때 창 내용: 가운데 펫 뷰 + 그 위의 밥그릇·똥 뷰.
final class BuddyContainerView: NSView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("코드로만 만든다") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// 밥그릇(진행 막대·개수)과 똥. 밥그릇·똥 자리의 클릭만 받고, 나머지는 아래 펫 뷰로 통과시킨다 (PLAN.md 18.4).
final class NurtureLayerView: NSView {
    var onBowl: (() -> Void)?
    var onPoop: (() -> Void)?

    private let bowlEmpty = CALayer(), bowlFull = CALayer()
    private let count = CATextLayer()
    private let barBack = CALayer(), barFill = CALayer()
    private var poops: [CALayer] = []
    private var poopCount = 0
    private var progress: Double = 0
    private var u: CGFloat { bounds.height / NurtureLayout.size.height }
    private var scale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        for l in [bowlEmpty, bowlFull] {
            l.frame = bounds
            l.contentsGravity = .resize
            layer?.addSublayer(l)
        }
        barBack.frame = rect(NurtureLayout.progressBar)
        barBack.cornerRadius = barBack.frame.height / 2
        barBack.backgroundColor = NSColor.black.withAlphaComponent(0.18).cgColor
        barFill.frame = barBack.frame
        barFill.anchorPoint = .zero
        barFill.position = barBack.frame.origin
        barFill.cornerRadius = barBack.cornerRadius
        barFill.backgroundColor = NSColor(red: 1, green: 0.75, blue: 0.3, alpha: 1).cgColor
        barFill.bounds.size.width = 0
        layer?.addSublayer(barBack)
        layer?.addSublayer(barFill)
        // 밥 개수: 어떤 배경에서도 보이게 흰 배지
        count.fontSize = 5 * u
        count.font = NSFont.systemFont(ofSize: 5 * u, weight: .heavy)
        count.foregroundColor = NSColor(white: 0.2, alpha: 1).cgColor
        count.alignmentMode = .center
        count.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
        count.cornerRadius = 3 * u
        count.borderColor = NSColor(white: 0, alpha: 0.12).cgColor
        count.borderWidth = 0.5
        let a = NurtureLayout.countAnchor
        count.frame = rect(CGRect(x: a.x - 3, y: a.y - 3, width: 10, height: 6.5))
        layer?.addSublayer(count)
        for i in 0..<NurtureLayout.poopSpots.count {
            let p = CALayer()
            p.frame = rect(NurtureLayout.poopRect(i))
            p.contentsGravity = .resize
            p.isHidden = true
            layer?.addSublayer(p)
            poops.append(p)
        }
        loadImages()
    }

    required init?(coder: NSCoder) { fatalError("코드로만 만든다") }

    /// 위가 0인 128×96 단위 사각형 → 레이어 좌표 (아래가 0)
    private func rect(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX * u, y: bounds.height - r.maxY * u, width: r.width * u, height: r.height * u)
    }

    private func image(_ part: NurturePart, size: CGSize) -> CGImage? {
        let r = ImageRenderer(content: NurtureArtwork(part: part).frame(width: size.width, height: size.height))
        r.scale = scale
        return r.cgImage
    }

    private func loadImages() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        bowlEmpty.contents = image(.bowl(full: false), size: bounds.size)
        bowlFull.contents = image(.bowl(full: true), size: bounds.size)
        let poop = image(.poop, size: rect(NurtureLayout.poopRect(0)).size)
        for p in poops { p.contents = poop }
        for l in [bowlEmpty, bowlFull, count] + poops { l.contentsScale = scale }
        CATransaction.commit()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        loadImages()
    }

    /// 밥 개수·진행 막대·똥을 상태에 맞춘다. `newPoop`이면 새로 생긴 똥이 툭 떨어진다.
    func update(_ n: BuddyNurture, newPoop: Bool = false) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        bowlFull.isHidden = n.meals == 0
        bowlEmpty.isHidden = n.meals > 0
        count.string = n.meals > 1 ? "×\(n.meals)" : ""
        count.isHidden = n.meals < 2
        if n.progress != progress {
            progress = n.progress
            barFill.bounds.size.width = barBack.bounds.width * progress
        }
        for (i, p) in poops.enumerated() {
            let show = i < n.poops
            if show, p.isHidden, newPoop {
                let drop = CAKeyframeAnimation(keyPath: "transform.scale")
                drop.values = [0.2, 1.15, 0.95, 1]
                drop.keyTimes = [0, 0.5, 0.8, 1]
                drop.duration = 0.35
                p.add(drop, forKey: "drop")
            }
            p.isHidden = !show
        }
        poopCount = n.poops
        CATransaction.commit()
    }

    /// 치운 똥(`index`번째)이 반짝이며 사라진다.
    func cleanAway(index: Int) {
        guard poops.indices.contains(index), let root = layer else { return }
        let ghost = CALayer()
        ghost.frame = poops[index].frame
        ghost.contents = poops[index].contents
        ghost.contentsScale = scale
        ghost.opacity = 0
        root.addSublayer(ghost)
        let poof = CAAnimationGroup()
        let grow = CABasicAnimation(keyPath: "transform.scale"); grow.fromValue = 1; grow.toValue = 1.4
        let fade = CABasicAnimation(keyPath: "opacity"); fade.fromValue = 1; fade.toValue = 0
        poof.animations = [grow, fade]
        poof.duration = 0.3

        let star = CATextLayer()
        star.string = "✨"
        star.fontSize = 8 * u
        star.alignmentMode = .center
        star.contentsScale = scale
        star.frame = CGRect(x: ghost.frame.midX - 6 * u, y: ghost.frame.midY, width: 12 * u, height: 10 * u)
        star.opacity = 0
        root.addSublayer(star)
        let rise = CABasicAnimation(keyPath: "position.y"); rise.byValue = 8 * u
        let twinkle = CAKeyframeAnimation(keyPath: "opacity"); twinkle.values = [0, 1, 1, 0]; twinkle.keyTimes = [0, 0.2, 0.6, 1]
        let sparkle = CAAnimationGroup()
        sparkle.animations = [rise, twinkle]
        sparkle.duration = 0.7

        CATransaction.begin()
        CATransaction.setCompletionBlock { ghost.removeFromSuperlayer(); star.removeFromSuperlayer() }
        ghost.add(poof, forKey: "poof")
        star.add(sparkle, forKey: "sparkle")
        CATransaction.commit()
    }

    /// 빈 밥그릇을 눌렀을 때 그릇을 흔든다.
    func shakeBowl() {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
        a.values = [0, -1.5 * u, 1.5 * u, -1 * u, 1 * u, 0]
        a.duration = 0.35
        bowlEmpty.add(a, forKey: "shake")
        barBack.add(a, forKey: "shake")
        barFill.add(a, forKey: "shake")
    }

    // MARK: 클릭

    /// 밥그릇·똥 자리만 받는다 (나머지는 nil → 아래 펫 뷰가 받음)
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview else { return nil }
        let p = convert(point, from: superview)
        return what(at: p) == nil ? nil : self
    }

    private func what(at p: CGPoint) -> NurtureLayout.Hit? {
        NurtureLayout.hit(CGPoint(x: p.x, y: bounds.height - p.y), u: u, poops: poopCount)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        switch what(at: convert(event.locationInWindow, from: nil)) {
        case .bowl: onBowl?()
        case .poop: onPoop?()
        case nil: break
        }
    }
}
