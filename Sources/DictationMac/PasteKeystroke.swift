import CoreGraphics
import DictationCore
import Foundation

enum PasteKeystroke {
    private static let vKeyCode: CGKeyCode = 9
    private static let commandKeyCode: CGKeyCode = 55
    private static let pollNanoseconds: UInt64 = 20_000_000
    private static let blockingFlags: CGEventFlags = [
        .maskControl, .maskAlternate, .maskShift, .maskCommand, .maskSecondaryFn,
    ]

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
