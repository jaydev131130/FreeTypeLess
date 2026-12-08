import DictationCore
import Foundation

/// 취소, 실패, 막힌 경우.
@MainActor enum FailureChecks {
    private static let lateResultSeconds: Double = 0.3
    private static let lateResultWaitNanoseconds: UInt64 = 600_000_000

    static func run(_ h: CheckHarness) async {
        await shortTap(h)
        await silentAudio(h)
        await transcriberFailure(h)
        await escapeDuringTranscription(h)
        await interrupted(h)
        await modelNotReady(h)
        await recorderStartFailure(h)
    }

    private static func shortTap(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        _ = await rig.startAndWaitReady()
        rig.hold(seconds: 0.1)
        h.check("short tap: recorder cancelled", rig.recorder.log == ["start", "cancel"])
        h.check("short tap: too-short HUD", rig.hud.last == .tooShort)
        h.check("short tap: no insertion", rig.inserter.inserted.isEmpty && rig.isIdle)
        rig.tearDown()
    }

    private static func silentAudio(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        rig.recorder.audio = RecordedAudio(samples: [0, 0, 0], peakLevel: 0)
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.hud.last == .noSpeech }
        h.check("silent: no-speech HUD", rig.hud.last == .noSpeech)
        h.check("silent: no insertion", rig.inserter.inserted.isEmpty && rig.isIdle)
        rig.tearDown()
    }

    private static func transcriberFailure(_ h: CheckHarness) async {
        let rig = SelfTestRig(transcriber: FakeTranscriber(shouldFail: true))
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.hud.last == .failed }
        h.check("failure: failed HUD", rig.hud.last == .failed)
        h.check("failure: idle, error sound, no insertion", rig.isIdle && rig.sounds.played.contains(.error) && rig.inserter.inserted.isEmpty)
        rig.tearDown()
    }

    private static func escapeDuringTranscription(_ h: CheckHarness) async {
        let slow = StubbornTranscriber(text: SelfTestRig.transcript, delaySeconds: lateResultSeconds)
        let rig = SelfTestRig(transcriber: slow)
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.isTranscribing }
        rig.hotkeys.send(.escape)
        h.check("escape: cancelled HUD and idle", rig.hud.last == .cancelled && rig.isIdle)
        try? await Task.sleep(nanoseconds: lateResultWaitNanoseconds)
        h.check("escape: late result not inserted", rig.inserter.inserted.isEmpty)
        h.check("escape: late result leaves HUD alone", rig.hud.last == .cancelled)
        rig.tearDown()
    }

    private static func interrupted(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        _ = await rig.startAndWaitReady()
        rig.press()
        rig.hotkeys.send(.interrupted)
        h.check("interrupted: recorder cancelled", rig.recorder.log == ["start", "cancel"])
        h.check("interrupted: silent hide, no insertion", rig.hud.calls.last?.hideAfter == 0 && rig.inserter.inserted.isEmpty)
        h.check("interrupted: idle", rig.isIdle)
        rig.tearDown()
    }

    private static func modelNotReady(_ h: CheckHarness) async {
        let rig = SelfTestRig(transcriber: NeverReadyTranscriber())
        rig.coordinator.start()
        _ = await waitUntil { rig.coordinator.state.model == .downloading(fraction: NeverReadyTranscriber.fraction) }
        rig.hold()
        h.check("model not ready: no recording", rig.recorder.log.isEmpty)
        h.check("model not ready: preparing HUD", rig.hud.last == .modelPreparing(.downloading(fraction: NeverReadyTranscriber.fraction)))
        rig.tearDown()
    }

    private static func recorderStartFailure(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        rig.recorder.startError = .noInputDevice
        _ = await rig.startAndWaitReady()
        rig.press()
        h.check("recorder failure: no-input HUD", rig.hud.last == .noInputDevice)
        h.check("recorder failure: idle, escape released", rig.isIdle && rig.hotkeys.escapeCaptured == false)
        rig.tearDown()
    }
}
