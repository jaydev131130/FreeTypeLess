import DictationCore
import Foundation

/// 녹음 꼬리, 손쉬운 사용 재등록, 🌐 키 충돌 감지.
@MainActor enum TailAndAccessibilityChecks {
    private static let tailSeconds: Double = 0.2
    private static let settleNanoseconds: UInt64 = 400_000_000

    static func run(_ h: CheckHarness) async {
        await tailDelaysStop(h)
        await cancelDuringTail(h)
        await accessibilityReregister(h)
        await globeKey(h)
    }

    private static func tailDelaysStop(_ h: CheckHarness) async {
        let rig = SelfTestRig(tailSeconds: tailSeconds)
        _ = await rig.startAndWaitReady()
        rig.hold()
        h.check("tail: recorder not stopped immediately", rig.recorder.log == ["start"])
        _ = await waitUntil { rig.hud.last == .done }
        h.check("tail: stopped after the wait and inserted", rig.recorder.log == ["start", "stop"] && rig.inserter.inserted.count == 1)
        rig.tearDown()
    }

    private static func cancelDuringTail(_ h: CheckHarness) async {
        let rig = SelfTestRig(tailSeconds: tailSeconds)
        _ = await rig.startAndWaitReady()
        rig.hold()
        rig.hotkeys.send(.escape)
        try? await Task.sleep(nanoseconds: settleNanoseconds)
        h.check("tail cancel: recorder cancelled, never stopped", rig.recorder.log == ["start", "cancel"])
        h.check("tail cancel: no insertion, idle, cancelled HUD", rig.inserter.inserted.isEmpty && rig.isIdle && rig.hud.last == .cancelled)
        rig.tearDown()
    }

    private static func accessibilityReregister(_ h: CheckHarness) async {
        let rig = SelfTestRig(settings: Settings(hotkey: .rightCommand))
        rig.hotkeys.registration = .needsAccessibility
        rig.permissions.accessibility = .denied
        _ = await rig.startAndWaitReady()
        try? await Task.sleep(nanoseconds: settleNanoseconds / 2)
        h.check("accessibility: no re-register while denied", rig.hotkeys.registered.count == 1)
        rig.hotkeys.registration = .registered
        rig.permissions.accessibility = .granted
        _ = await waitUntil { rig.coordinator.hotkeyRegistration == .registered }
        h.check("accessibility: re-registered after grant", rig.hotkeys.registered == [.rightCommand, .rightCommand])
        try? await Task.sleep(nanoseconds: settleNanoseconds / 2)
        h.check("accessibility: polling stops once registered", rig.hotkeys.registered.count == 2)
        rig.tearDown()
    }

    private static func globeKey(_ h: CheckHarness) async {
        let conflict = SelfTestRig(globeKeySetting: 1)
        let missing = SelfTestRig(globeKeySetting: nil)
        let clear = SelfTestRig(globeKeySetting: 0)
        let otherKey = SelfTestRig(settings: Settings(hotkey: .rightOption), globeKeySetting: 1)
        for rig in [conflict, missing, clear, otherKey] { rig.coordinator.start() }
        h.check("globe: nonzero value conflicts", conflict.coordinator.globeKeyConflict)
        h.check("globe: missing key conflicts", missing.coordinator.globeKeyConflict)
        h.check("globe: do-nothing has no conflict", !clear.coordinator.globeKeyConflict)
        h.check("globe: only matters for Fn", !otherKey.coordinator.globeKeyConflict)
        for rig in [conflict, missing, clear, otherKey] { rig.tearDown() }
    }
}
