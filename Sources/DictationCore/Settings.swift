import Foundation

public enum HotkeyKind: Sendable, Equatable {
    case modifierOnly(keyCode: UInt16)
    case combination(keyCode: UInt32, carbonModifiers: UInt32)
}

public enum HotkeyPreset: String, Sendable, Codable, CaseIterable {
    case fn
    case rightOption
    case rightCommand
    case controlOptionD
    case controlOptionR
    case optionSpace

    private static let controlKey: UInt32 = 0x1000
    private static let optionKey: UInt32 = 0x0800

    public var kind: HotkeyKind {
        switch self {
        case .fn: return .modifierOnly(keyCode: 63)
        case .rightOption: return .modifierOnly(keyCode: 61)
        case .rightCommand: return .modifierOnly(keyCode: 54)
        case .controlOptionD: return .combination(keyCode: 2, carbonModifiers: Self.controlKey | Self.optionKey)
        case .controlOptionR: return .combination(keyCode: 15, carbonModifiers: Self.controlKey | Self.optionKey)
        case .optionSpace: return .combination(keyCode: 49, carbonModifiers: Self.optionKey)
        }
    }

    public var needsAccessibility: Bool {
        if case .modifierOnly = kind { return true }
        return false
    }

    public var display: String {
        switch self {
        case .fn: return "Fn (🌐)"
        case .rightOption: return "오른쪽 ⌥"
        case .rightCommand: return "오른쪽 ⌘"
        case .controlOptionD: return "⌃⌥D"
        case .controlOptionR: return "⌃⌥R"
        case .optionSpace: return "⌥Space"
        }
    }
}

public enum TriggerMode: String, Sendable, Codable, CaseIterable {
    case hold
    case toggle
}

public struct Settings: Sendable, Codable, Equatable {
    public var hotkey: HotkeyPreset
    public var trigger: TriggerMode
    public var language: DictationLanguage
    public var style: DictationStyle
    public var appendTrailingSpace: Bool
    public var soundsEnabled: Bool

    public init(
        hotkey: HotkeyPreset = .fn,
        trigger: TriggerMode = .hold,
        language: DictationLanguage = .korean,
        style: DictationStyle = .clean,
        appendTrailingSpace: Bool = true,
        soundsEnabled: Bool = true
    ) {
        self.hotkey = hotkey
        self.trigger = trigger
        self.language = language
        self.style = style
        self.appendTrailingSpace = appendTrailingSpace
        self.soundsEnabled = soundsEnabled
    }

    public static let `default` = Settings()

    public static func decode(_ data: Data?) -> Settings {
        guard let data, let decoded = try? JSONDecoder().decode(Settings.self, from: data) else { return .default }
        return decoded
    }

    public func encoded() -> Data? { try? JSONEncoder().encode(self) }
}

public enum Limits {
    public static let minimumHoldSeconds: Double = 0.3
    public static let maximumRecordingSeconds: Double = 600
    public static let silencePeakLevel: Float = 0.01
    public static let historyCount = 10
    public static let clipboardRestoreSeconds: Double = 1.2
    public static let recordingTailSeconds: Double = 0.15
    public static let clipboardSnapshotMaxBytes = 10 * 1024 * 1024
    public static let modifierReleaseWaitSeconds: Double = 1.0
}
