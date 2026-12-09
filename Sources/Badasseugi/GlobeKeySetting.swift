import AppKit
import DictationCore
import Foundation

enum GlobeKeySetting {
    private static let suite = "com.apple.HIToolbox"
    private static let key = "AppleFnUsageType"
    private static let doNothingValue = 0
    private static let keyboardSettingsURL = "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"

    static func currentValue() -> Int? {
        (UserDefaults(suiteName: suite)?.object(forKey: key) as? NSNumber)?.intValue
    }

    static func conflicts(value: Int?) -> Bool { value != doNothingValue }

    @MainActor static func openKeyboardSettings() {
        guard let url = URL(string: keyboardSettingsURL) else { return }
        NSWorkspace.shared.open(url)
    }
}
