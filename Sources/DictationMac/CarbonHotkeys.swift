import Carbon.HIToolbox
import DictationCore
import Foundation

/// Carbon 단축키 등록부. C 콜백은 문맥을 잡지 않으므로 static으로 이벤트를 넘긴다.
enum CarbonHotkeys {
    static let mainID: UInt32 = 1
    static let escapeID: UInt32 = 2
    static let escapeKeyCode: UInt32 = 53
    private static let signature: OSType = 0x4244_5347  // 'BDSG'

    /// 메인 액터에서만 읽고 쓴다.
    @MainActor static var sink: (@MainActor (HotkeyEvent) -> Void)?
    private static var handlerInstalled = false

    static func register(keyCode: UInt32, modifiers: UInt32, id: UInt32) -> EventHotKeyRef? {
        installHandlerIfNeeded()
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        return status == noErr ? ref : nil
    }

    static func unregister(_ ref: EventHotKeyRef?) {
        if let ref { UnregisterEventHotKey(ref) }
    }

    private static func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        var types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let status = InstallEventHandler(GetApplicationEventTarget(), carbonCallback, 2, &types, nil, nil)
        handlerInstalled = status == noErr
    }

    fileprivate static func map(id: UInt32, kind: UInt32) -> HotkeyEvent? {
        let pressed = kind == UInt32(kEventHotKeyPressed)
        switch id {
        case mainID: return pressed ? .pressed : .released
        case escapeID: return pressed ? .escape : nil
        default: return nil
        }
    }
}

/// 문맥을 잡지 않는 C 콜백. 이벤트를 받은 순서대로 메인 큐에 넘긴다.
private func carbonCallback(
    _: EventHandlerCallRef?, _ event: EventRef?, _: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
        nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
    guard status == noErr, let mapped = CarbonHotkeys.map(id: hotKeyID.id, kind: GetEventKind(event)) else {
        return OSStatus(eventNotHandledErr)
    }
    DispatchQueue.main.async {
        MainActor.assumeIsolated { CarbonHotkeys.sink?(mapped) }
    }
    return noErr
}
