import DictationCore
import Foundation

@MainActor enum SettingsChecks {
    static func run(_ h: CheckHarness) async {
        let rig = SelfTestRig()
        _ = await rig.startAndWaitReady()
        h.check("settings: hotkey registered at start", rig.hotkeys.registered == [.fn])
        rig.coordinator.send(.settingsChanged(Settings.default.with(hotkey: .rightCommand)))
        h.check("settings: hotkey re-registered", rig.hotkeys.registered == [.fn, .rightCommand])
        h.check("settings: saved", rig.store.load().hotkey == .rightCommand)
        rig.coordinator.send(.settingsChanged(rig.coordinator.state.settings.with(soundsEnabled: false)))
        h.check("settings: non-hotkey change does not re-register", rig.hotkeys.registered.count == 2)
        h.check("settings: toggle saved", rig.store.load().soundsEnabled == false)
        rig.tearDown()
    }
}
