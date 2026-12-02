import AppKit

/// 메뉴 막대 아이콘. SF Symbol `dock.rectangle`에 상태 표시를 겹쳐 그린다.
///
/// - 고정 중: Dock 아이콘 + 오른쪽 아래 자물쇠
/// - 쉬는 중·꺼짐: Dock 아이콘만
/// - 문제 있음(권한 없음 등): 경고 삼각형
///
/// 템플릿 이미지라서 메뉴 막대의 밝은/어두운 모양에 맞춰 시스템이 색을 입힌다.
@MainActor
enum MenuBarIcon {
    enum Kind: Hashable { case locked, unlocked, problem }

    private static var cache: [Kind: NSImage] = [:]

    static func image(_ kind: Kind) -> NSImage {
        if let cached = cache[kind] { return cached }
        let image = make(kind)
        cache[kind] = image
        return image
    }

    private static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) ?? NSImage()
    }

    private static func make(_ kind: Kind) -> NSImage {
        let base = symbol(kind == .problem ? "exclamationmark.triangle" : "dock.rectangle", pointSize: 15, weight: .regular)
        guard kind == .locked else {
            base.isTemplate = true
            base.accessibilityDescription = "DockGuard"
            return base
        }

        let lock = symbol("lock.fill", pointSize: 8.5, weight: .bold)
        // 자물쇠가 Dock 아이콘 오른쪽 아래에 살짝 걸치도록 캔버스를 조금 넓힌다.
        let size = NSSize(width: ceil(base.size.width + lock.size.width * 0.45), height: ceil(max(base.size.height, 16)))
        let image = NSImage(size: size, flipped: false) { _ in
            let baseRect = NSRect(x: 0, y: (size.height - base.size.height) / 2, width: base.size.width, height: base.size.height)
            base.draw(in: baseRect)

            let lockRect = NSRect(x: size.width - lock.size.width, y: 0, width: lock.size.width, height: lock.size.height)
            // 자물쇠 둘레를 지워서 Dock 아이콘 선과 겹쳐 보이지 않게 한다.
            if let context = NSGraphicsContext.current {
                context.compositingOperation = .destinationOut
                NSBezierPath(roundedRect: lockRect.insetBy(dx: -1.5, dy: -1.5), xRadius: 2.5, yRadius: 2.5).fill()
                context.compositingOperation = .sourceOver
            }
            lock.draw(in: lockRect)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "DockGuard"
        return image
    }
}
