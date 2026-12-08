import Foundation

/// `--selftest`: 화면 없이 가짜 장치로 조정자를 점검한다.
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
