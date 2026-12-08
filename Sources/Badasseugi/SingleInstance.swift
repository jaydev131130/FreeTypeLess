import AppKit

enum SingleInstance {
    /// 같은 번들 ID의 다른 복사본이 이미 떠 있는지. 번들 ID가 없으면(개발 중 실행) 검사하지 않는다.
    static func anotherCopyIsRunning() -> Bool {
        guard let identifier = Bundle.main.bundleIdentifier else { return false }
        let myPID = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .contains { $0.processIdentifier != myPID }
    }
}
