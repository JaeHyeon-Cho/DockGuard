import AppKit
import ApplicationServices
import CoreGraphics

/// Dock이 지금 어느 모니터에 있는지 알아낸다. (PLAN.md 9.2 실험 3-1)
///
/// 1. Dock 프로세스가 가진 Dock 레벨 창의 위치 — 별도 권한 없이 위치(bounds)는 보인다.
/// 2. 안 되면 NSScreen의 frame과 visibleFrame 차이 (Dock이 있는 모니터만 줄어듦, 자동 숨김이면 못 씀).
nonisolated enum DockLocator {
    enum Method: Sendable {
        case dockWindow, screenInset
        var label: String {
            switch self {
            case .dockWindow: String(localized: "Dock 창")
            case .screenInset: String(localized: "화면 여백")
            }
        }
    }

    /// 찾으면 displays의 인덱스와 쓴 방법. 못 찾으면 nil.
    @MainActor
    static func locate(in displays: [DisplayInfo]) -> (index: Int, method: Method)? {
        let bounds = displays.map(\.bounds)
        if let i = displayIndex(containing: dockWindowBounds(), in: bounds) {
            return (i, .dockWindow)
        }
        if let i = displayIndexByInset(displays) {
            return (i, .screenInset)
        }
        return nil
    }

    /// Dock 프로세스가 가진, Dock 레벨(20)의 화면에 보이는 창들의 위치 (CG 전역 좌표).
    static func dockWindowBounds() -> [CGRect] {
        guard let dockPID = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        let dockLevel = Int(CGWindowLevelForKey(.dockWindow))
        return list.compactMap { w in
            guard (w[kCGWindowOwnerPID as String] as? Int32) == dockPID,
                  (w[kCGWindowLayer as String] as? Int) == dockLevel,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: dict)
            else { return nil }
            return rect
        }
    }

    /// Dock 막대(아이콘이 놓인 부분)의 위치·크기 (CG 전역 좌표, 왼쪽 위 원점).
    /// 손쉬운 사용 API로 Dock 앱의 목록 요소(AXList)를 읽는다. 권한이 없거나 못 찾으면 nil. (PLAN.md 11.4 실험 1)
    static func dockBarFrame() -> CGRect? {
        guard AXIsProcessTrusted(),
              let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier
        else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)  // Dock이 바쁠 때 메인 스레드를 오래 붙잡지 않게
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXChildrenAttribute as CFString, &value) == .success,
              let children = value as? [AXUIElement]
        else { return nil }
        for child in children {
            var role: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &role)
            guard (role as? String) == (kAXListRole as String) else { continue }
            var position: CFTypeRef?, size: CFTypeRef?
            guard AXUIElementCopyAttributeValue(child, kAXPositionAttribute as CFString, &position) == .success,
                  AXUIElementCopyAttributeValue(child, kAXSizeAttribute as CFString, &size) == .success,
                  let position, let size,
                  CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
            else { continue }
            var origin = CGPoint.zero, extent = CGSize.zero
            AXValueGetValue(position as! AXValue, .cgPoint, &origin)
            AXValueGetValue(size as! AXValue, .cgSize, &extent)
            guard extent.width > 0, extent.height > 0 else { continue }
            return CGRect(origin: origin, size: extent)
        }
        return nil
    }

    /// Dock 창이 가장 많이 겹치는 모니터 (겹치는 넓이가 그 창의 절반 이상일 때만).
    static func displayIndex(containing windows: [CGRect], in displays: [CGRect]) -> Int? {
        var best: (index: Int, area: Double)?
        for window in windows where window.width > 0 && window.height > 0 {
            for (i, display) in displays.enumerated() {
                let overlap = window.intersection(display)
                guard !overlap.isNull else { continue }
                let area = Double(overlap.width * overlap.height)
                if area >= Double(window.width * window.height) / 2, area > (best?.area ?? 0) {
                    best = (i, area)
                }
            }
        }
        return best?.index
    }

    @MainActor
    private static func displayIndexByInset(_ displays: [DisplayInfo]) -> Int? {
        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
            let f = screen.frame, v = screen.visibleFrame
            // Dock은 아래·왼쪽·오른쪽 중 하나를 차지한다 (위쪽 줄어듦은 메뉴 막대).
            if v.minY - f.minY > 1 || v.minX - f.minX > 1 || f.maxX - v.maxX > 1 {
                return displays.firstIndex { $0.id == number.uint32Value }
            }
        }
        return nil
    }
}

/// Dock을 대상 모니터로 옮긴다. (PLAN.md 9.2 실험 3-2에서 확인한 방법)
///
/// 막기를 잠깐 끄고 → 커서를 대상 모니터 아래 끝 가운데로 보내 → 아래로 미는 합성 이동 이벤트를 보내고 →
/// Dock이 넘어오면(또는 시간이 지나면) 커서와 막기 상태를 반드시 원래대로 되돌린다.
@MainActor
enum DockMover {
    struct Result {
        let moved: Bool
        let before: String
        let after: String
        let elapsed: TimeInterval
    }

    private(set) static var isRunning = false

    /// 이벤트를 보내는 최대 시간. 실험에서는 0.3~0.5초에 넘어옴.
    static let attemptDuration: TimeInterval = 2
    static let stepInterval: Duration = .milliseconds(20)
    /// 이 시간 안에 사용자가 마우스를 움직였으면 "쓰는 중"으로 보고 미룬다.
    static let idleThreshold: TimeInterval = 0.5

    /// 사용자가 최근에 마우스를 움직였거나 버튼을 누르고 있는지.
    static var isUserUsingMouse: Bool {
        let since = { (type: CGEventType) in
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
        }
        let recent = [CGEventType.mouseMoved, .leftMouseDragged, .rightMouseDragged, .leftMouseDown, .rightMouseDown, .scrollWheel]
            .map(since).min() ?? .infinity
        return recent < idleThreshold || NSEvent.pressedMouseButtons != 0
    }

    static func moveDock(to target: Int, displays: [DisplayInfo], names: [String]) async -> Result {
        let started = Date()
        let describe: (Int?) -> String = { $0.map { names[$0] } ?? String(localized: "알 수 없음") }
        let before = DockLocator.locate(in: displays)?.index

        guard !isRunning, displays.indices.contains(target) else {
            return Result(moved: false, before: describe(before), after: describe(before), elapsed: 0)
        }
        if before == target {
            return Result(moved: true, before: describe(before), after: describe(before), elapsed: 0)
        }

        isRunning = true
        let originalCursor = CGEvent(source: nil)?.location
        CursorGuard.paused.store(true, ordering: .relaxed)  // 사용자 설정(enabled)은 건드리지 않는다
        defer {
            if let originalCursor { CGWarpMouseCursorPosition(originalCursor) }
            CursorGuard.paused.store(false, ordering: .relaxed)
            isRunning = false
        }

        let rect = displays[target].bounds
        let point = CGPoint(x: rect.midX, y: rect.maxY - 1)
        Log.app.notice("Dock 옮기기 시작: \(describe(before), privacy: .public) → \(names[target], privacy: .public)")

        let deadline = Date().addingTimeInterval(attemptDuration)
        var step = 0
        while Date() < deadline {
            // 아래로 미는 이동: 위치는 마지막 줄, 이동량은 아래(+y)
            if let event = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left) {
                event.setIntegerValueField(.mouseEventDeltaX, value: 0)
                event.setIntegerValueField(.mouseEventDeltaY, value: 4)
                event.post(tap: .cghidEventTap)
            }
            step += 1
            try? await Task.sleep(for: stepInterval)
            if step % 5 == 0, DockLocator.locate(in: displays)?.index == target {
                let elapsed = Date().timeIntervalSince(started)
                Log.app.notice("Dock 옮기기 성공 (\(elapsed, format: .fixed(precision: 2), privacy: .public)초)")
                return Result(moved: true, before: describe(before), after: names[target], elapsed: elapsed)
            }
        }

        let after = DockLocator.locate(in: displays)?.index
        Log.app.error("Dock 옮기기 실패 (\(attemptDuration, privacy: .public)초 안에 안 넘어옴)")
        return Result(moved: false, before: describe(before), after: describe(after), elapsed: Date().timeIntervalSince(started))
    }
}
