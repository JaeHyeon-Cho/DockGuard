import Carbon.HIToolbox
import Foundation

/// 전역 단축키 하나 (Carbon `RegisterEventHotKey`).
///
/// 키보드 이벤트 탭을 쓰지 않으므로 추가 권한이 필요 없고, 다른 키 입력은 전혀 보지 않는다.
/// 시스템이 "이 조합이 눌렸다"는 이벤트만 앱에 보내 준다.
/// 쓰고 나면 반드시 `unregister()`를 부른다.
final class HotKey {
    /// ⌃⌥⌘D
    static let defaultKeyCode = UInt32(kVK_ANSI_D)
    static let defaultModifiers = UInt32(controlKey | optionKey | cmdKey)
    static let defaultLabel = "⌃⌥⌘D"

    private static let signature: OSType = 0x446B_4764  // 'DkGd'

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    /// 등록에 실패하면(다른 앱이 이미 같은 조합을 독점 등록함 등) nil.
    init?(keyCode: UInt32 = defaultKeyCode, modifiers: UInt32 = defaultModifiers, action: @escaping () -> Void) {
        self.action = action

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(), hotKeyEventHandler, 1, &eventType,
            Unmanaged.passUnretained(self).toOpaque(), &handlerRef
        )
        guard installStatus == noErr else {
            Log.app.error("단축키 처리기 설치 실패: \(installStatus, privacy: .public)")
            return nil
        }

        let id = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(
            keyCode, modifiers, id, GetApplicationEventTarget(),
            OptionBits(kEventHotKeyExclusive),  // 다른 앱이 이미 독점 등록했으면 실패하게
            &hotKeyRef
        )
        guard status == noErr, hotKeyRef != nil else {
            Log.app.error("단축키 등록 실패: \(status, privacy: .public)")
            if let handlerRef { RemoveEventHandler(handlerRef) }
            handlerRef = nil
            return nil
        }
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }

    fileprivate func fire(_ id: EventHotKeyID) {
        guard id.signature == Self.signature, id.id == 1 else { return }
        action()
    }
}

/// Carbon 이벤트 처리기. 앱 이벤트 대상(메인 스레드)에서 불린다.
private nonisolated let hotKeyEventHandler: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var id = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
        nil, MemoryLayout<EventHotKeyID>.size, nil, &id
    )
    guard status == noErr else { return status }
    let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
    MainActor.assumeIsolated { hotKey.fire(id) }
    return noErr
}
