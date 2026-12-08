import DictationCore
import Foundation

/// 가짜 장치를 모두 쥐고 조정자를 돌려 보는 시험대.
@MainActor final class SelfTestRig {
    nonisolated static let transcript = "안녕하세요,\n 테스트입니다."
    nonisolated static let sanitized = "안녕하세요, 테스트입니다."
    nonisolated static let pollSeconds: Double = 0.05
    nonisolated static let holdSeconds: Double = 0.5

    let recorder = FakeRecorder()
    let hotkeys = FakeHotkeys()
    let inserter = FakeInserter()
    let permissions = FakePermissions()
    let frontApp = FakeFrontApp()
    let sounds = FakeSounds()
    let store: InMemorySettingsStore
    let hud = RecordingHUD()
    let clock = TestClock()
    let coordinator: AppCoordinator

    init(
        transcriber: any Transcribing = FakeTranscriber(text: SelfTestRig.transcript),
        settings: Settings = .default,
        replacements: ReplacementTable = .empty,
        tailSeconds: Double = 0,
        globeKeySetting: Int? = 0
    ) {
        store = InMemorySettingsStore(settings)
        let dependencies = AppDependencies(
            transcriber: transcriber, recorder: recorder, hotkeys: hotkeys, inserter: inserter,
            permissions: permissions, frontApp: frontApp, sounds: sounds, settingsStore: store,
            loadReplacements: { (replacements, nil) }, replacementsFileURL: nil)
        let clock = self.clock
        coordinator = AppCoordinator(dependencies: dependencies, hud: hud, now: { clock.current },
            tailSeconds: tailSeconds, accessibilityPollSeconds: SelfTestRig.pollSeconds,
            readGlobeKeySetting: { globeKeySetting })
    }

    var phase: Phase { coordinator.state.phase }
    var isIdle: Bool { phase == .idle }
    var isTranscribing: Bool { if case .transcribing = phase { return true } else { return false } }

    /// 시작하고 모델이 준비될 때까지 기다린다.
    func startAndWaitReady() async -> Bool {
        coordinator.start()
        return await waitUntil { coordinator.state.model == .ready }
    }

    func press() { hotkeys.send(.pressed) }
    func release() { hotkeys.send(.released) }

    func hold(seconds: Double = SelfTestRig.holdSeconds) {
        press()
        clock.advance(seconds)
        release()
    }

    func tearDown() { coordinator.stop() }
}
