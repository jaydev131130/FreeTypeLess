import AppKit
import DictationCore
import Foundation

/// macOS의 "🌐 키를 누를 때" 설정. Fn을 뗄 때 시스템이 따로 동작하는지 읽는다.
enum GlobeKeySetting {
    private static let suite = "com.apple.HIToolbox"
    private static let key = "AppleFnUsageType"
    /// 값 0이 "아무것도 안 함".
    private static let doNothingValue = 0
    private static let keyboardSettingsURL = "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"

    /// 설정값. 키가 없으면 nil (기본값은 시스템 동작이 켜져 있다).
    static func currentValue() -> Int? {
        (UserDefaults(suiteName: suite)?.object(forKey: key) as? NSNumber)?.intValue
    }

    static func conflicts(value: Int?) -> Bool { value != doNothingValue }

    @MainActor static func openKeyboardSettings() {
        guard let url = URL(string: keyboardSettingsURL) else { return }
        NSWorkspace.shared.open(url)
    }
}
