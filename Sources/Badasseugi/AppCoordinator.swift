import AppKit
import Combine
import DictationCore
import os

/// DictationReducer를 감싼 얇은 껍데기. 상태를 쥐고, 사건을 넣고, 효과를 실행한다.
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
    let log = Logger(subsystem: "local.badasseugi", category: "coordinator")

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

    /// Fn 단축키인데 시스템의 🌐 키 동작이 "아무것도 안 함"이 아니다.
    var globeKeyConflict: Bool {
        state.settings.hotkey == .fn && GlobeKeySetting.conflicts(value: readGlobeKeySetting())
    }

    // MARK: - 사건 처리

    /// 사건을 넣는다. 효과 실행 중에 생긴 사건은 줄을 세워 현재 효과 목록이 끝난 뒤 처리한다.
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

    // MARK: - 시작과 끝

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

    // MARK: - 모델, 권한, 교정표

    /// 모델 준비를 (다시) 시작한다. 안내 창의 "다시 시도"도 이것을 쓴다.
    func startPrepare() {
        let transcriber = dependencies.transcriber
        Task.detached {
            await transcriber.prepare { model in
                // 상태 순서를 지키려고 FIFO인 메인 큐로 넘긴다.
                DispatchQueue.main.async { [weak self] in
                    MainActor.assumeIsolated { self?.send(.modelStateChanged(model)) }
                }
            }
        }
    }

    /// 손쉬운 사용 권한이 나중에 허용됐으면 단축키를 다시 등록한다. 메뉴를 열 때와 안내 창을 새로 고칠 때 부른다.
    func refreshAccessibility() {
        guard hotkeyRegistration == .needsAccessibility, dependencies.permissions.accessibility == .granted else { return }
        perform(.registerHotkey(state.settings.hotkey))
    }

    func refreshReplacements() { _ = loadReplacementTable() }

    /// 교정표를 읽고 오류 표시를 갱신한다. 형식이 틀리면 마지막 정상 표가 돌아온다.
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

    /// 권한이 허용되면 바로 다시 등록하려고 주기적으로 본다. 등록이 끝나면 멈춘다.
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
