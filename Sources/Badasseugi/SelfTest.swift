import Foundation

enum SelfTest {
    @MainActor static func run() async -> Bool {
        let harness = CheckHarness()
        await FlowChecks.run(harness)
        await FailureChecks.run(harness)
        await SettingsChecks.run(harness)
        await TailAndAccessibilityChecks.run(harness)
        print(harness.summary)
        return harness.passed
    }
}
