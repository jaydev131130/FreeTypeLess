import Foundation

// 화면에 보이는 한국어 문구를 한곳에 모은다.

extension HUDContent {
    public var text: String {
        switch self {
        case .recording: return "녹음 중"
        case .transcribing: return "변환 중"
        case .done: return "완료"
        case .copiedOnly(.noAccessibility): return "복사됨 — ⌘V로 붙여넣으세요 (손쉬운 사용 권한 없음)"
        case .copiedOnly(.frontAppChanged): return "복사됨 — ⌘V로 붙여넣으세요 (앱이 바뀜)"
        case .copiedOnly(.secureInput): return "복사됨 — ⌘V로 붙여넣으세요 (보안 입력 칸)"
        case .cancelled: return "취소됨"
        case .tooShort: return "길게 누른 채 말하세요"
        case .noSpeech: return "음성이 감지되지 않았습니다"
        case let .modelPreparing(model): return model.statusText
        case .microphoneNeeded: return "마이크 권한을 허용한 뒤 다시 눌러 주세요"
        case .microphoneDenied: return "마이크 권한이 꺼져 있습니다"
        case .noInputDevice: return "마이크를 찾을 수 없습니다"
        case .failed: return "받아쓰기에 실패했습니다"
        }
    }
}

extension ModelState {
    public var statusText: String {
        switch self {
        case .notReady: return "모델 준비 전"
        case let .downloading(fraction): return "모델 내려받는 중 \(Int((fraction * 100).rounded()))%"
        case .loading: return "모델 준비 중"
        case .ready: return "준비됨"
        case .failed: return "모델을 준비하지 못했습니다"
        }
    }
}

extension TriggerMode {
    public var label: String {
        switch self {
        case .hold: return "누르는 동안 녹음"
        case .toggle: return "눌러서 시작, 다시 눌러서 끝"
        }
    }
}

extension DictationLanguage {
    public var label: String {
        switch self {
        case .korean: return "한국어"
        case .english: return "영어"
        case .auto: return "자동 감지 (4초 미만은 부정확할 수 있음)"
        }
    }
}

extension DictationStyle {
    public var label: String {
        switch self {
        case .clean: return "깔끔하게 (군말 제거)"
        case .verbatim: return "말한 그대로"
        }
    }
}

extension ReplacementError {
    public var message: String {
        switch self {
        case .fileTooLarge: return "단어 교정표 파일이 너무 큽니다 (256KB 이하)"
        case .invalidFormat: return "단어 교정표 형식이 올바르지 않습니다"
        case .tooManyRules: return "단어 교정표 규칙이 너무 많습니다 (1,000개 이하)"
        case .ruleTooLong: return "단어 교정표 규칙이 너무 깁니다 (200자 이하)"
        case .emptyFrom: return "단어 교정표에 찾을 말이 빈 규칙이 있습니다"
        }
    }
}

public enum AppText {
    public static let appName = "FreeTypeLess"
    public static let disclaimerLocal = "음성과 글은 이 Mac 밖으로 나가지 않습니다"

    public static let globeKeyAdvice = "시스템 설정 > 키보드에서 “🌐 키를 누를 때”를 “아무것도 안 함”으로 바꿔 주세요"
    public static let fnKeyboardAdvice = "Apple 키보드가 아니면 Fn이 전달되지 않을 수 있습니다. 그때는 오른쪽 ⌥나 오른쪽 ⌘를 고르세요"
    public static let accessibilityNeededForKey = "이 단축키는 손쉬운 사용 권한이 있어야 동작합니다"

    public static func hotkeySummary(_ settings: Settings) -> String {
        "\(settings.hotkey.display) · \(settings.trigger.label)"
    }
}
