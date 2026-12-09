import Foundation

public struct FrontApp: Sendable, Equatable {
    public let bundleID: String?
    public let pid: Int32

    public init(bundleID: String?, pid: Int32) {
        self.bundleID = bundleID
        self.pid = pid
    }
}

@MainActor public protocol FrontAppProviding: AnyObject {
    func current() -> FrontApp?
}

public enum HotkeyEvent: Sendable, Equatable {
    case pressed
    case released
    case escape
    case interrupted
}

public enum HotkeyRegistration: Sendable, Equatable {
    case registered
    case needsAccessibility
    case failed
}

@MainActor public protocol HotkeyMonitoring: AnyObject {
    var onEvent: (@MainActor (HotkeyEvent) -> Void)? { get set }
    func register(_ preset: HotkeyPreset) -> HotkeyRegistration
    func setEscapeCaptured(_ captured: Bool)
    func unregister()
}

public enum RecorderError: Error, Sendable, Equatable {
    case permissionDenied
    case noInputDevice
    case engineFailed
}

public struct RecordedAudio: Sendable, Equatable {
    public static let sampleRate: Double = 16_000

    public let samples: [Float]
    public let peakLevel: Float

    public init(samples: [Float], peakLevel: Float) {
        self.samples = samples
        self.peakLevel = peakLevel
    }

    public var seconds: Double { Double(samples.count) / Self.sampleRate }
}

@MainActor public protocol AudioCapturing: AnyObject {
    var onLevel: (@MainActor (Float) -> Void)? { get set }
    var onFailure: (@MainActor (RecorderError) -> Void)? { get set }
    func start() throws
    func stop() -> RecordedAudio
    func cancel()
}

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
    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async
    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput
}

public enum PermissionStatus: Sendable, Equatable { case granted, denied, notDetermined }
public enum SettingsPane: Sendable, Equatable { case microphone, accessibility }

@MainActor public protocol PermissionProviding: AnyObject {
    var microphone: PermissionStatus { get }
    var accessibility: PermissionStatus { get }
    func requestMicrophone() async -> PermissionStatus
    func promptAccessibility()
    func openSettings(_ pane: SettingsPane)
}

public struct InsertionRequest: Sendable, Equatable {
    public let text: String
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
    case nothing
}

@MainActor public protocol TextInserting: AnyObject {
    func insert(_ request: InsertionRequest) async -> InsertionOutcome
    func copyOnly(_ text: String)
}

public enum SoundCue: Sendable, Equatable { case start, stop, error }

@MainActor public protocol SoundPlaying: AnyObject {
    func play(_ cue: SoundCue)
}

public protocol SettingsStoring: Sendable {
    func load() -> Settings
    func save(_ settings: Settings)
}
