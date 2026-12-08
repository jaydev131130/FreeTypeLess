import DictationCore
import Foundation

/// 정상 흐름과 방식별 동작.
@MainActor enum FlowChecks {
    static func run(_ h: CheckHarness) async {
        await holdFlow(h)
        await replacements(h)
        await copiedOnly(h)
        await toggleMode(h)
    }

    private static func holdFlow(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.hud.last == .done }
        h.check("hold: recorder start then stop", rig.recorder.log == ["start", "stop"])
        h.check("hold: one insertion", rig.inserter.inserted.count == 1)
        h.check("hold: inserted text sanitised", rig.inserter.inserted.first?.text == SelfTestRig.sanitized)
        h.check("hold: expected app is the front app at press", rig.inserter.inserted.first?.expectedApp == rig.frontApp.app)
        h.check("hold: history updated", rig.coordinator.state.history.items == [SelfTestRig.sanitized])
        h.check("hold: HUD recording, transcribing, done", rig.hud.contents == [.recording, .transcribing, .done])
        h.check("hold: back to idle", rig.isIdle)
        h.check("hold: escape released", rig.hotkeys.escapeCaptured == false)
        h.check("hold: start and stop sounds", rig.sounds.played == [.start, .stop])
        rig.tearDown()
    }

    private static func replacements(_ h: CheckHarness) async {
        let json = #"{"replacements":[{"from":"테스트","to":"TEST"}]}"#
        guard let table = try? ReplacementTable.parse(Data(json.utf8)) else {
            h.check("replacements: table parses", false)
            return
        }
        let rig = SelfTestRig(replacements: table)
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.hud.last == .done }
        h.check("replacements: applied before insertion", rig.inserter.inserted.first?.text == "안녕하세요, TEST입니다.")
        rig.tearDown()
    }

    private static func copiedOnly(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        rig.inserter.outcome = .copiedOnly(.frontAppChanged)
        _ = await rig.startAndWaitReady()
        rig.hold()
        _ = await waitUntil { rig.hud.last == .copiedOnly(.frontAppChanged) }
        h.check("copied-only: HUD shows copied-only", rig.hud.last == .copiedOnly(.frontAppChanged))
        rig.tearDown()
    }

    private static func toggleMode(_ h: CheckHarness) async {
        let rig = SelfTestRig(settings: Settings(trigger: .toggle))
        _ = await rig.startAndWaitReady()
        rig.press()
        rig.clock.advance(SelfTestRig.holdSeconds)
        rig.release()
        h.check("toggle: release does not stop", rig.recorder.log == ["start"])
        rig.press()
        _ = await waitUntil { rig.hud.last == .done }
        h.check("toggle: second press stops and inserts", rig.recorder.log == ["start", "stop"] && rig.inserter.inserted.count == 1)
        rig.tearDown()
    }
}
