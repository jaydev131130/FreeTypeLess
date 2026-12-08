import AppKit
import DictationCore

/// Fn·오른쪽 ⌥·오른쪽 ⌘ 같은 단독 키를 NSEvent 모니터로 감지한다.
@MainActor
final class ModifierKeyWatcher {
    private enum Source {
        case function
        /// 왼쪽·오른쪽을 구분하는 장치별 비트.
        case deviceBit(UInt)
    }

    private let keyCode: UInt16
    private let source: Source
    private let emit: @MainActor (HotkeyEvent) -> Void
    private var monitors: [Any] = []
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
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            let code = event.keyCode, flags = event.modifierFlags, type = event.type
            MainActor.assumeIsolated { self?.handle(type: type, keyCode: code, flags: flags) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            let code = event.keyCode, flags = event.modifierFlags, type = event.type
            MainActor.assumeIsolated { self?.handle(type: type, keyCode: code, flags: flags) }
            return event
        }) { monitors.append(local) }
        observeSleep()
    }

    func stop() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors = []
        sleepObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        sleepObservers = []
        isHeld = false
        interruptedWhileHeld = false
    }

    private func handle(type: NSEvent.EventType, keyCode code: UInt16, flags: NSEvent.ModifierFlags) {
        switch type {
        case .flagsChanged:
            let down = isDown(in: flags)
            if code == keyCode { handleModifier(isDown: down) } else if isHeld && !down { handleModifier(isDown: false) }
        case .keyDown where isHeld && !interruptedWhileHeld:
            interruptedWhileHeld = true
            emit(.interrupted)
        default: break
        }
    }

    private func handleModifier(isDown: Bool) {
        guard isDown != isHeld else { return }
        isHeld = isDown
        if isDown { interruptedWhileHeld = false }
        emit(isDown ? .pressed : .released)
    }

    private func isDown(in flags: NSEvent.ModifierFlags) -> Bool {
        switch source {
        case .function: return flags.contains(.function)
        case let .deviceBit(bit): return flags.rawValue & bit != 0
        }
    }

    /// 잠자기 중에는 뗌 이벤트를 놓칠 수 있으므로 눌림 상태를 풀어 준다.
    private func observeSleep() {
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
        case 61: return .deviceBit(0x40)  // NX_DEVICERALTKEYMASK
        case 54: return .deviceBit(0x10)  // NX_DEVICERCMDKEYMASK
        default: return nil
        }
    }
}
