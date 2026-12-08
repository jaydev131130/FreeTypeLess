import Foundation

// 실제 시스템 없이 화면과 조정자를 만들고 검사하기 위한 가짜 구현.

public struct FakeTranscriber: Transcribing {
    public let text: String
    public let delaySeconds: Double
    public let shouldFail: Bool

    public init(text: String = "가짜 받아쓰기 결과입니다.", delaySeconds: Double = 0, shouldFail: Bool = false) {
        self.text = text
        self.delaySeconds = delaySeconds
        self.shouldFail = shouldFail
    }

    public func prepare(onState: @escaping @Sendable (ModelState) -> Void) async {
        onState(.loading)
        onState(.ready)
    }

    public func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        if delaySeconds > 0 { try await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000)) }
        try Task.checkCancellation()
        if shouldFail { throw RecorderError.engineFailed }
        return TranscriptionOutput(text: text, seconds: delaySeconds)
    }
}

@MainActor public final class FakeRecorder: AudioCapturing {
    public var onLevel: (@MainActor (Float) -> Void)?
    public var onFailure: (@MainActor (RecorderError) -> Void)?
    public var startError: RecorderError?
    public var audio = RecordedAudio(samples: Array(repeating: 0.1, count: 16_000), peakLevel: 0.5)
    public private(set) var log: [String] = []

    public init() {}

    public func start() throws {
        log.append("start")
        if let startError { throw startError }
    }

    public func stop() -> RecordedAudio {
        log.append("stop")
        return audio
    }

    public func cancel() { log.append("cancel") }
}

@MainActor public final class FakeInserter: TextInserting {
    public var outcome: InsertionOutcome = .pasted
    public private(set) var inserted: [InsertionRequest] = []
    public private(set) var copied: [String] = []

    public init() {}

    public func insert(_ request: InsertionRequest) async -> InsertionOutcome {
        inserted.append(request)
        return outcome
    }

    public func copyOnly(_ text: String) { copied.append(text) }
}

@MainActor public final class FakeHotkeys: HotkeyMonitoring {
    public var onEvent: (@MainActor (HotkeyEvent) -> Void)?
    public var registration: HotkeyRegistration = .registered
    public private(set) var registered: [HotkeyPreset] = []
    public private(set) var escapeCaptured = false

    public init() {}

    public func register(_ preset: HotkeyPreset) -> HotkeyRegistration {
        registered.append(preset)
        return registration
    }

    public func setEscapeCaptured(_ captured: Bool) { escapeCaptured = captured }
    public func unregister() {}
    public func send(_ event: HotkeyEvent) { onEvent?(event) }
}

@MainActor public final class FakePermissions: PermissionProviding {
    public var microphone: PermissionStatus
    public var accessibility: PermissionStatus
    public private(set) var opened: [SettingsPane] = []

    public init(microphone: PermissionStatus = .granted, accessibility: PermissionStatus = .granted) {
        self.microphone = microphone
        self.accessibility = accessibility
    }

    public func requestMicrophone() async -> PermissionStatus {
        if microphone == .notDetermined { microphone = .granted }
        return microphone
    }

    public func promptAccessibility() {}
    public func openSettings(_ pane: SettingsPane) { opened.append(pane) }
}

@MainActor public final class FakeFrontApp: FrontAppProviding {
    public var app: FrontApp?

    public init(app: FrontApp? = FrontApp(bundleID: "com.example.editor", pid: 100)) {
        self.app = app
    }

    public func current() -> FrontApp? { app }
}

@MainActor public final class FakeSounds: SoundPlaying {
    public private(set) var played: [SoundCue] = []

    public init() {}

    public func play(_ cue: SoundCue) { played.append(cue) }
}

public final class InMemorySettingsStore: SettingsStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Settings

    public init(_ settings: Settings = .default) {
        stored = settings
    }

    public func load() -> Settings {
        lock.withLock { stored }
    }

    public func save(_ settings: Settings) {
        lock.withLock { stored = settings }
    }
}
