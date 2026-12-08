import Foundation

// 앱의 두 절반(시스템 어댑터 / 화면·조정자)이 맞물리는 계약.
// 여기 있는 타입과 프로토콜만 보고 양쪽을 따로 구현할 수 있어야 한다.

// MARK: - 맨 앞 앱

public struct FrontApp: Sendable, Equatable {
    public let bundleID: String?
    public let pid: Int32

    public init(bundleID: String?, pid: Int32) {
        self.bundleID = bundleID
        self.pid = pid
    }
}

@MainActor public protocol FrontAppProviding: AnyObject {
    /// 지금 맨 앞에 있는 앱. 알 수 없으면 nil.
    func current() -> FrontApp?
}

// MARK: - 단축키

public enum HotkeyEvent: Sendable, Equatable {
    case pressed
    case released
    case escape
    /// 단독 키(Fn 등)를 누른 채 다른 키를 눌렀다. 받아쓰기가 아니라 일반 단축키이므로 조용히 취소한다.
    case interrupted
}

public enum HotkeyRegistration: Sendable, Equatable {
    case registered
    /// 단독 키는 손쉬운 사용 권한이 있어야 감지된다.
    case needsAccessibility
    case failed
}

@MainActor public protocol HotkeyMonitoring: AnyObject {
    /// 누름·뗌·Esc가 순서대로 메인 액터에서 불린다.
    var onEvent: (@MainActor (HotkeyEvent) -> Void)? { get set }
    /// 이전 등록을 지우고 새로 등록한다.
    func register(_ preset: HotkeyPreset) -> HotkeyRegistration
    /// 녹음·변환 중에만 Esc를 가로챈다.
    func setEscapeCaptured(_ captured: Bool)
    func unregister()
}

// MARK: - 녹음

public enum RecorderError: Error, Sendable, Equatable {
    case permissionDenied
    case noInputDevice
    case engineFailed
}

public struct RecordedAudio: Sendable, Equatable {
    public static let sampleRate: Double = 16_000

    /// 16kHz 모노.
    public let samples: [Float]
    /// 녹음 중 가장 컸던 입력 크기 (0...1). 무음 판정에 쓴다.
    public let peakLevel: Float

    public init(samples: [Float], peakLevel: Float) {
        self.samples = samples
        self.peakLevel = peakLevel
    }

    public var seconds: Double { Double(samples.count) / Self.sampleRate }
}

@MainActor public protocol AudioCapturing: AnyObject {
    /// 입력 크기 0...1. 초당 10~20번 정도, 메인 액터에서 불린다.
    var onLevel: (@MainActor (Float) -> Void)? { get set }
    /// 녹음 도중 장치가 사라지는 등 계속할 수 없을 때 불린다.
    var onFailure: (@MainActor (RecorderError) -> Void)? { get set }
    func start() throws
    /// 녹음을 멈추고 16kHz 모노로 바꿔 돌려준다. 파일로 저장하지 않는다.
    func stop() -> RecordedAudio
    /// 녹음을 멈추고 버린다.
    func cancel()
}

// MARK: - 받아쓰기

public enum ModelState: Sendable, Equatable {
    case notReady
    case downloading(fraction: Double)
    case loading
    case ready
    case failed
}

public enum DictationLanguage: String, Sendable, Codable, CaseIterable { case korean, english, auto }
public enum DictationStyle: String, Sendable, Codable, CaseIterable { case clean, verbatim }

public struct TranscriptionRequest: Sendable {
    public let audio: RecordedAudio
    public let language: DictationLanguage
    public let style: DictationStyle

    public init(audio: RecordedAudio, language: DictationLanguage, style: DictationStyle) {
        self.audio = audio
        self.language = language
        self.style = style
    }
}

public struct TranscriptionOutput: Sendable, Equatable {
    public let text: String
    public let seconds: Double

    public init(text: String, seconds: Double) {
        self.text = text
        self.seconds = seconds
    }
}

public protocol Transcribing: Sendable {
    /// 모델을 내려받고 로딩한다. 진행 상태를 여러 번 알린다. 이미 준비됐으면 바로 .ready.
    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async
    /// Task가 취소되면 CancellationError를 던진다.
    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput
}

// MARK: - 권한

public enum PermissionStatus: Sendable, Equatable { case granted, denied, notDetermined }
public enum SettingsPane: Sendable, Equatable { case microphone, accessibility }

@MainActor public protocol PermissionProviding: AnyObject {
    var microphone: PermissionStatus { get }
    /// 손쉬운 사용. 매번 새로 확인한다.
    var accessibility: PermissionStatus { get }
    func requestMicrophone() async -> PermissionStatus
    /// 시스템의 손쉬운 사용 허용 안내를 띄운다.
    func promptAccessibility()
    func openSettings(_ pane: SettingsPane)
}

// MARK: - 글 넣기

public struct InsertionRequest: Sendable, Equatable {
    /// 이미 정리된 글 (제어 문자 없음).
    public let text: String
    /// 단축키를 누른 순간의 맨 앞 앱.
    public let expectedApp: FrontApp?
    public let appendTrailingSpace: Bool

    public init(text: String, expectedApp: FrontApp?, appendTrailingSpace: Bool) {
        self.text = text
        self.expectedApp = expectedApp
        self.appendTrailingSpace = appendTrailingSpace
    }
}

public enum CopyOnlyReason: Sendable, Equatable { case noAccessibility, frontAppChanged, secureInput }

public enum InsertionOutcome: Sendable, Equatable {
    case pasted
    case copiedOnly(CopyOnlyReason)
    /// 글이 비어 아무것도 하지 않음. 클립보드도 건드리지 않음.
    case nothing
}

@MainActor public protocol TextInserting: AnyObject {
    /// InsertionPolicy에 따라 붙여넣거나 복사만 한다. 붙여넣은 경우 잠시 뒤 클립보드를 되돌린다.
    func insert(_ request: InsertionRequest) async -> InsertionOutcome
    /// 최근 목록에서 다시 복사할 때.
    func copyOnly(_ text: String)
}

// MARK: - 효과음, 설정 저장

public enum SoundCue: Sendable, Equatable { case start, stop, error }

@MainActor public protocol SoundPlaying: AnyObject {
    func play(_ cue: SoundCue)
}

public protocol SettingsStoring: Sendable {
    func load() -> Settings
    func save(_ settings: Settings)
}
