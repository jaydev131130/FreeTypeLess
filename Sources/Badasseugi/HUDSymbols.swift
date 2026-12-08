import DictationCore

extension HUDContent {
    /// 문구 옆에 놓는 SF Symbol 이름.
    var symbolName: String {
        switch self {
        case .recording: return "mic.fill"
        case .transcribing: return "waveform"
        case .done: return "checkmark.circle"
        case .copiedOnly: return "doc.on.clipboard"
        case .cancelled: return "xmark.circle"
        case .tooShort: return "hand.tap"
        case .noSpeech: return "mic.slash"
        case .modelPreparing: return "arrow.down.circle"
        case .microphoneNeeded, .microphoneDenied, .noInputDevice: return "mic.slash"
        case .failed: return "exclamationmark.triangle"
        }
    }
}
