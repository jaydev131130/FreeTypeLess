import Foundation

/// 단축키를 감지하는 방식.
public enum HotkeyKind: Sendable, Equatable {
    /// Fn처럼 다른 키 없이 혼자 누르는 키. 수식키 변화 이벤트로 감지하며 손쉬운 사용 권한이 필요하다.
    case modifierOnly(keyCode: UInt16)
    /// 수식키 + 일반 키 조합. Carbon 단축키로 등록하며 권한이 필요 없다.
    case combination(keyCode: UInt32, carbonModifiers: UInt32)
}

/// 고를 수 있는 단축키 후보.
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
    /// 누르고 있는 동안 녹음.
    case hold
    /// 한 번 눌러 시작, 다시 눌러 끝.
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

    /// 저장된 값이 없거나 깨졌으면 기본값.
    public static func decode(_ data: Data?) -> Settings {
        guard let data, let decoded = try? JSONDecoder().decode(Settings.self, from: data) else { return .default }
        return decoded
    }

    public func encoded() -> Data? { try? JSONEncoder().encode(self) }
}

public enum Limits {
    /// 이보다 짧게 누르면 실수로 본다.
    public static let minimumHoldSeconds: Double = 0.3
    public static let maximumRecordingSeconds: Double = 600
    /// 이보다 조용하면 말이 없었다고 본다.
    public static let silencePeakLevel: Float = 0.01
    public static let historyCount = 10
    /// 느린 앱(Electron, 원격 데스크톱)이 클립보드를 읽을 시간을 준다.
    public static let clipboardRestoreSeconds: Double = 1.2
    /// 단축키를 뗀 뒤 마지막 음절이 잘리지 않도록 조금 더 녹음한다.
    public static let recordingTailSeconds: Double = 0.15
    /// 이보다 큰 클립보드 내용은 저장·복원하지 않는다.
    public static let clipboardSnapshotMaxBytes = 10 * 1024 * 1024
    /// 붙여넣기 전에 누르고 있던 수식키가 떨어지기를 기다리는 최대 시간.
    public static let modifierReleaseWaitSeconds: Double = 1.0
}
