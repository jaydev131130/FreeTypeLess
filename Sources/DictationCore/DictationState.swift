import Foundation

public enum HUDContent: Sendable, Equatable {
    case recording
    case transcribing
    case done
    case copiedOnly(CopyOnlyReason)
    case cancelled
    case tooShort
    case noSpeech
    case modelPreparing(ModelState)
    case microphoneNeeded
    case microphoneDenied
    case noInputDevice
    case failed
}

public enum Phase: Sendable, Equatable {
    case idle
    case recording(startedAt: Date, frontApp: FrontApp?)
    case transcribing(frontApp: FrontApp?)
}

public struct DictationState: Sendable, Equatable {
    public var phase: Phase
    public var model: ModelState
    public var settings: Settings
    public var history: History

    public init(
        phase: Phase = .idle, model: ModelState = .notReady, settings: Settings = .default,
        history: History = History()
    ) {
        self.phase = phase
        self.model = model
        self.settings = settings
        self.history = history
    }
}

public enum DictationEvent: Sendable, Equatable {
    case hotkeyPressed(at: Date, frontApp: FrontApp?, microphone: PermissionStatus)
    case hotkeyReleased(at: Date)
    case escapePressed
    case hotkeyInterrupted
    case maxDurationReached
    case recorderFailed(RecorderError)
    case transcriptionFinished(text: String)
    case transcriptionFailed
    case inserted(InsertionOutcome)
    case modelStateChanged(ModelState)
    case settingsChanged(Settings)
    case systemWillSleep
}

public enum DictationEffect: Sendable, Equatable {
    case startRecording
    case stopRecordingAndTranscribe
    case cancelRecording
    case cancelTranscription
    case insert(InsertionRequest)
    case showHUD(HUDContent, hideAfter: Double?)
    case play(SoundCue)
    case captureEscape(Bool)
    case requestMicrophone
    case openSettings(SettingsPane)
    case registerHotkey(HotkeyPreset)
    case saveSettings(Settings)
}

public enum HUDDuration {
    public static let brief: Double = 1.2
    public static let notice: Double = 2.0
    public static let long: Double = 3.0
}

public enum DictationReducer {
    public static func reduce(_ state: DictationState, _ event: DictationEvent) -> (DictationState, [DictationEffect]) {
        switch event {
        case let .hotkeyPressed(at, frontApp, microphone):
            return pressed(state, at: at, frontApp: frontApp, microphone: microphone)
        case let .hotkeyReleased(at):
            return released(state, at: at)
        case .escapePressed:
            return cancelled(state, showNotice: true)
        case .systemWillSleep, .hotkeyInterrupted:
            guard case .recording = state.phase else { return (state, []) }
            return cancelled(state, showNotice: false)
        case .maxDurationReached:
            guard case let .recording(_, frontApp) = state.phase else { return (state, []) }
            return stopAndTranscribe(state, frontApp: frontApp)
        case let .recorderFailed(error):
            return recorderFailed(state, error)
        case let .transcriptionFinished(text):
            return finished(state, text: text)
        case .transcriptionFailed:
            guard case .transcribing = state.phase else { return (state, []) }
            return (with(state, phase: .idle), [.captureEscape(false)] + sound(.error, state) + [.showHUD(.failed, hideAfter: HUDDuration.long)])
        case let .inserted(outcome):
            guard state.phase == .idle else { return (state, []) }
            return (state, insertedEffects(outcome))
        case let .modelStateChanged(model):
            var next = state
            next.model = model
            return (next, [])
        case let .settingsChanged(settings):
            var next = state
            next.settings = settings
            let rebind: [DictationEffect] = settings.hotkey == state.settings.hotkey ? [] : [.registerHotkey(settings.hotkey)]
            return (next, rebind + [.saveSettings(settings)])
        }
    }

    private static func with(_ state: DictationState, phase: Phase) -> DictationState {
        var next = state
        next.phase = phase
        return next
    }

    private static func sound(_ cue: SoundCue, _ state: DictationState) -> [DictationEffect] {
        state.settings.soundsEnabled ? [.play(cue)] : []
    }

    private static func pressed(
        _ state: DictationState, at: Date, frontApp: FrontApp?, microphone: PermissionStatus
    ) -> (DictationState, [DictationEffect]) {
        switch state.phase {
        case .transcribing:
            return (state, [])
        case let .recording(_, recordingApp):
            guard state.settings.trigger == .toggle else { return (state, []) }
            return stopAndTranscribe(state, frontApp: recordingApp)
        case .idle:
            guard state.model == .ready else {
                return (state, [.showHUD(.modelPreparing(state.model), hideAfter: HUDDuration.notice)])
            }
            switch microphone {
            case .denied:
                return (state, [.showHUD(.microphoneDenied, hideAfter: HUDDuration.long), .openSettings(.microphone)])
            case .notDetermined:
                return (state, [.requestMicrophone, .showHUD(.microphoneNeeded, hideAfter: HUDDuration.long)])
            case .granted:
                let next = with(state, phase: .recording(startedAt: at, frontApp: frontApp))
                return (next, sound(.start, state) + [.startRecording, .captureEscape(true), .showHUD(.recording, hideAfter: nil)])
            }
        }
    }

    private static func released(_ state: DictationState, at: Date) -> (DictationState, [DictationEffect]) {
        guard state.settings.trigger == .hold, case let .recording(startedAt, frontApp) = state.phase else {
            return (state, [])
        }
        guard at.timeIntervalSince(startedAt) >= Limits.minimumHoldSeconds else {
            return (
                with(state, phase: .idle),
                [.cancelRecording, .captureEscape(false), .showHUD(.tooShort, hideAfter: HUDDuration.notice)]
            )
        }
        return stopAndTranscribe(state, frontApp: frontApp)
    }

    private static func stopAndTranscribe(_ state: DictationState, frontApp: FrontApp?) -> (DictationState, [DictationEffect]) {
        (
            with(state, phase: .transcribing(frontApp: frontApp)),
            [.stopRecordingAndTranscribe] + sound(.stop, state) + [.showHUD(.transcribing, hideAfter: nil)]
        )
    }

    private static func cancelled(_ state: DictationState, showNotice: Bool) -> (DictationState, [DictationEffect]) {
        let stop: DictationEffect
        switch state.phase {
        case .idle: return (state, [])
        case .recording: stop = .cancelRecording
        case .transcribing: stop = .cancelTranscription
        }
        let notice = DictationEffect.showHUD(.cancelled, hideAfter: showNotice ? HUDDuration.brief : 0)
        return (with(state, phase: .idle), [stop, .captureEscape(false), notice])
    }

    private static func recorderFailed(_ state: DictationState, _ error: RecorderError) -> (DictationState, [DictationEffect]) {
        guard case .recording = state.phase else { return (state, []) }
        let content: HUDContent
        switch error {
        case .permissionDenied: content = .microphoneDenied
        case .noInputDevice: content = .noInputDevice
        case .engineFailed: content = .failed
        }
        return (
            with(state, phase: .idle),
            [.cancelRecording, .captureEscape(false)] + sound(.error, state) + [.showHUD(content, hideAfter: HUDDuration.long)]
        )
    }

    private static func finished(_ state: DictationState, text: String) -> (DictationState, [DictationEffect]) {
        guard case let .transcribing(frontApp) = state.phase else { return (state, []) }
        let cleaned = TextSanitizer.clean(text)
        guard !cleaned.isEmpty else {
            return (with(state, phase: .idle), [.captureEscape(false), .showHUD(.noSpeech, hideAfter: HUDDuration.notice)])
        }
        var next = with(state, phase: .idle)
        next.history = state.history.adding(cleaned)
        let request = InsertionRequest(
            text: cleaned, expectedApp: frontApp, appendTrailingSpace: state.settings.appendTrailingSpace)
        return (next, [.captureEscape(false), .insert(request)])
    }

    private static func insertedEffects(_ outcome: InsertionOutcome) -> [DictationEffect] {
        switch outcome {
        case .pasted: return [.showHUD(.done, hideAfter: HUDDuration.brief)]
        case let .copiedOnly(reason): return [.showHUD(.copiedOnly(reason), hideAfter: HUDDuration.long)]
        case .nothing: return [.showHUD(.noSpeech, hideAfter: HUDDuration.notice)]
        }
    }
}

extension RecordedAudio {
    public var isSilent: Bool { samples.isEmpty || peakLevel < Limits.silencePeakLevel }
}
