import AppKit
import Foundation

@MainActor func runApp(demo: Bool) {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate(dependencies: demo ? AppDependencies.demo() : AppDependencies.live())
    app.delegate = delegate
    app.run()
}

let arguments = CommandLine.arguments

if arguments.contains("--selftest") {
    Task { @MainActor in
        let passed = await SelfTest.run()
        exit(passed ? 0 : 1)
    }
    RunLoop.main.run()
} else if SingleInstance.anotherCopyIsRunning() {
    exit(0)
} else {
    MainActor.assumeIsolated { runApp(demo: arguments.contains("--demo")) }
}
