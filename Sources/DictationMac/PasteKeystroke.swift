import CoreGraphics
import DictationCore
import Foundation

/// ⌘V 키 입력을 보낸다. Return은 보내지 않는다.
enum PasteKeystroke {
    private static let vKeyCode: CGKeyCode = 9
    private static let commandKeyCode: CGKeyCode = 55
    private static let pollNanoseconds: UInt64 = 20_000_000
    private static let blockingFlags: CGEventFlags = [
        .maskControl, .maskAlternate, .maskShift, .maskCommand, .maskSecondaryFn,
    ]

    /// 눌려 있던 수식키가 떨어질 때까지 (최대 상한까지) 기다린다.
    static func waitForModifiersUp() async {
        let deadline = Date().addingTimeInterval(Limits.modifierReleaseWaitSeconds)
        while Date() < deadline {
            let flags = CGEventSource.flagsState(.combinedSessionState)
            if flags.intersection(blockingFlags).isEmpty { return }
            try? await Task.sleep(nanoseconds: pollNanoseconds)
        }
    }

    static func post() {
        let source = CGEventSource(stateID: .privateState)
        let steps: [(CGKeyCode, Bool, CGEventFlags)] = [
            (commandKeyCode, true, .maskCommand),
            (vKeyCode, true, .maskCommand),
            (vKeyCode, false, .maskCommand),
            (commandKeyCode, false, []),
        ]
        for (key, isDown, flags) in steps {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }
}
