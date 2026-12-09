import AppKit
import DictationCore

@MainActor
final class ModifierKeyWatcher {
    private enum Source {
        case function
        case deviceBit(UInt)
    }

    private let keyCode: UInt16
    private let source: Source
    private let emit: @MainActor (HotkeyEvent) -> Void
    private var monitors: [Any] = []
    private var keyDownMonitors: [Any] = []
    private var sleepObservers: [NSObjectProtocol] = []
    private var isHeld = false
    private var interruptedWhileHeld = false

    init?(keyCode: UInt16, emit: @escaping @MainActor (HotkeyEvent) -> Void) {
        guard let source = Self.source(for: keyCode) else { return nil }
        self.keyCode = keyCode
        self.source = source
        self.emit = emit
    }

    func start() {
        monitors = Self.addMonitors(matching: .flagsChanged) { [weak self] event in
            let code = event.keyCode, flags = event.modifierFlags
            MainActor.assumeIsolated { self?.handleFlags(keyCode: code, flags: flags) }
        }
        releaseHeldKeyOnSleep()
    }

    private static func addMonitors(matching mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> Void) -> [Any] {
        let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler)
        let local = NSEvent.addLocalMonitorForEvents(matching: mask) { event in
            handler(event)
            return event
        }
        return [global, local].compactMap { $0 }
    }

    private func watchOtherKeys(_ enabled: Bool) {
        keyDownMonitors.forEach { NSEvent.removeMonitor($0) }
        keyDownMonitors = []
        guard enabled else { return }
        keyDownMonitors = Self.addMonitors(matching: .keyDown) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleOtherKey() }
        }
    }

    func stop() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        watchOtherKeys(false)
        sleepObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        sleepObservers = []
        isHeld = false
        interruptedWhileHeld = false
    }

    private func handleFlags(keyCode code: UInt16, flags: NSEvent.ModifierFlags) {
        let down = isDown(in: flags)
        if code == keyCode { handleModifier(isDown: down) } else if isHeld && !down { handleModifier(isDown: false) }
    }

    private func handleOtherKey() {
        guard isHeld, !interruptedWhileHeld else { return }
        interruptedWhileHeld = true
        emit(.interrupted)
    }

    private func handleModifier(isDown: Bool) {
        guard isDown != isHeld else { return }
        isHeld = isDown
        if isDown { interruptedWhileHeld = false }
        watchOtherKeys(isDown)
        emit(isDown ? .pressed : .released)
    }

    private func isDown(in flags: NSEvent.ModifierFlags) -> Bool {
        switch source {
        case .function: return flags.contains(.function)
        case let .deviceBit(bit): return flags.rawValue & bit != 0
        }
    }

    private func releaseHeldKeyOnSleep() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            sleepObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.handleModifier(isDown: false) }
            })
        }
    }

    private static func source(for keyCode: UInt16) -> Source? {
        switch keyCode {
        case 63: return .function
        case 61: return .deviceBit(0x40)
        case 54: return .deviceBit(0x10)
        default: return nil
        }
    }
}
