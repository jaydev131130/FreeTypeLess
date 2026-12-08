import AppKit
import ApplicationServices
import Carbon.HIToolbox
import DictationCore

public final class SystemHotkeyMonitor: HotkeyMonitoring {
    public var onEvent: (@MainActor @Sendable (HotkeyEvent) -> Void)?

    private var comboRef: EventHotKeyRef?
    private var escapeRef: EventHotKeyRef?
    private var watcher: ModifierKeyWatcher?

    public init() {
        CarbonHotkeys.sink = { [weak self] event in self?.onEvent?(event) }
    }

    deinit {
        CarbonHotkeys.unregister(comboRef)
        CarbonHotkeys.unregister(escapeRef)
    }

    public func register(_ preset: HotkeyPreset) -> HotkeyRegistration {
        removeMainHotkey()
        CarbonHotkeys.sink = { [weak self] event in self?.onEvent?(event) }
        switch preset.kind {
        case let .combination(keyCode, modifiers):
            comboRef = CarbonHotkeys.register(keyCode: keyCode, modifiers: modifiers, id: CarbonHotkeys.mainID)
            return comboRef == nil ? .failed : .registered
        case let .modifierOnly(keyCode):
            return registerModifierOnly(keyCode: keyCode)
        }
    }

    public func setEscapeCaptured(_ captured: Bool) {
        CarbonHotkeys.unregister(escapeRef)
        escapeRef = nil
        guard captured else { return }
        escapeRef = CarbonHotkeys.register(keyCode: CarbonHotkeys.escapeKeyCode, modifiers: 0, id: CarbonHotkeys.escapeID)
    }

    public func unregister() {
        removeMainHotkey()
        setEscapeCaptured(false)
    }

    /// 권한이 없어도 모니터는 건다. 나중에 권한을 주면 바로 동작한다.
    private func registerModifierOnly(keyCode: UInt16) -> HotkeyRegistration {
        let emit: @MainActor (HotkeyEvent) -> Void = { [weak self] event in self?.onEvent?(event) }
        guard let watcher = ModifierKeyWatcher(keyCode: keyCode, emit: emit) else { return .failed }
        watcher.start()
        self.watcher = watcher
        return AXIsProcessTrusted() ? .registered : .needsAccessibility
    }

    private func removeMainHotkey() {
        CarbonHotkeys.unregister(comboRef)
        comboRef = nil
        watcher?.stop()
        watcher = nil
    }
}
