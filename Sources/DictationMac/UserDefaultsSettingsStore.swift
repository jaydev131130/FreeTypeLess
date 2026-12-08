import DictationCore
import Foundation

public final class UserDefaultsSettingsStore: SettingsStoring, @unchecked Sendable {
    private static let key = "badasseugi.settings"
    // UserDefaults는 스레드 안전하다.
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> Settings {
        Settings.decode(defaults.data(forKey: Self.key))
    }

    public func save(_ settings: Settings) {
        guard let data = settings.encoded() else {
            Log.error("설정 저장 실패: 인코딩")
            return
        }
        defaults.set(data, forKey: Self.key)
    }
}
