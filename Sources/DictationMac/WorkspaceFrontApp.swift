import AppKit
import DictationCore

public final class WorkspaceFrontApp: FrontAppProviding {
    public init() {}

    public func current() -> FrontApp? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return FrontApp(bundleID: app.bundleIdentifier, pid: app.processIdentifier)
    }
}
