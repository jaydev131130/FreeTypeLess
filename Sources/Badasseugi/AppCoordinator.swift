import AppKit
import Combine
import DictationCore
import os

@MainActor final class AppCoordinator: ObservableObject {
    @Published private(set) var state = DictationState()
    @Published private(set) var hotkeyRegistration: HotkeyRegistration?
    @Published private(set) var replacementError: ReplacementError?

    let dependencies: AppDependencies
    let hud: any HUDPresenting
    let now: () -> Date
    let tailSeconds: Double
    let accessibilityPollSeconds: Double
    let readGlobeKeySetting: () -> Int?
    let log = Logger(subsystem: "io.github.jaydev131130.freetypeless", category: "coordinator")

    var transcriptionTask: Task<Void, Never>?
    var transcriptionID = UUID()
    var isTailPending = false
    var accessibilityPollTask: Task<Void, Never>?
    var maxDurationTask: Task<Void, Never>?
    var sleepObserver: NSObjectProtocol?
    private var pendingEvents: [DictationEvent] = []
    private var isProcessing = false

    nonisolated static let defaultAccessibilityPollSeconds: Double = 2

    init(
        dependencies: AppDependencies, hud: any HUDPresenting, now: @escaping () -> Date = Date.init,
        tailSeconds: Double = Limits.recordingTailSeconds,
        accessibilityPollSeconds: Double = AppCoordinator.defaultAccessibilityPollSeconds,
        readGlobeKeySetting: @escaping () -> Int? = GlobeKeySetting.currentValue
    ) {
        self.dependencies = dependencies
        self.hud = hud
        self.now = now
        self.tailSeconds = tailSeconds
        self.accessibilityPollSeconds = accessibilityPollSeconds
        self.readGlobeKeySetting = readGlobeKeySetting
    }

    var globeKeyConflict: Bool {
        state.settings.hotkey == .fn && GlobeKeySetting.conflicts(value: readGlobeKeySetting())
    }

    func send(_ event: DictationEvent) {
        pendingEvents.append(event)
        guard !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        while !pendingEvents.isEmpty {
            process(pendingEvents.removeFirst())
        }
    }

    private func process(_ event: DictationEvent) {
        let (next, effects) = DictationReducer.reduce(state, event)
        if next != state { state = next }
        if case .recording = next.phase {} else { cancelMaxDurationTask() }
        for effect in effects { perform(effect) }
    }

    func start() {
        state.settings = dependencies.settingsStore.load()
        log.info("start hotkey=\(self.state.settings.hotkey.rawValue, privacy: .public)")
        perform(.registerHotkey(state.settings.hotkey))
        wireDevices()
        observeSleep()
        startPrepare()
        refreshReplacements()
    }

    func stop() {
        cancelMaxDurationTask()
        accessibilityPollTask?.cancel()
        transcriptionTask?.cancel()
        dependencies.hotkeys.unregister()
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        sleepObserver = nil
    }

    private func wireDevices() {
        let deps = dependencies
        deps.hotkeys.onEvent = { [weak self] event in self?.handle(event) }
        deps.recorder.onLevel = { [weak self] level in self?.hud.updateLevel(level) }
        deps.recorder.onFailure = { [weak self] error in self?.send(.recorderFailed(error)) }
    }

    private func handle(_ event: HotkeyEvent) {
        switch event {
        case .pressed:
            send(.hotkeyPressed(at: now(), frontApp: dependencies.frontApp.current(), microphone: dependencies.permissions.microphone))
        case .released: send(.hotkeyReleased(at: now()))
        case .escape: send(.escapePressed)
        case .interrupted: send(.hotkeyInterrupted)
        }
    }

    private func observeSleep() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.send(.systemWillSleep) }
        }
    }

    func startPrepare() {
        let transcriber = dependencies.transcriber
        Task.detached {
            await transcriber.prepare { model in
                DispatchQueue.main.async { [weak self] in
                    MainActor.assumeIsolated { self?.send(.modelStateChanged(model)) }
                }
            }
        }
    }

    func refreshAccessibility() {
        guard hotkeyRegistration == .needsAccessibility, dependencies.permissions.accessibility == .granted else { return }
        perform(.registerHotkey(state.settings.hotkey))
    }

    func refreshReplacements() { _ = loadReplacementTable() }

    func loadReplacementTable() -> ReplacementTable {
        let loaded = dependencies.loadReplacements()
        if loaded.error != replacementError { replacementError = loaded.error }
        return loaded.table
    }

    func setHotkeyRegistration(_ registration: HotkeyRegistration) {
        hotkeyRegistration = registration
        accessibilityPollTask?.cancel()
        accessibilityPollTask = nil
        if registration == .needsAccessibility { startAccessibilityPolling() }
    }

    private func startAccessibilityPolling() {
        let interval = UInt64(accessibilityPollSeconds * 1_000_000_000)
        accessibilityPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled else { return }
                self?.refreshAccessibility()
            }
        }
    }
}
