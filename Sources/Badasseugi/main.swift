import AppKit
import Foundation

// 메뉴 막대 받아쓰기 앱의 진입점.
// 옵션: --demo (가짜 구현으로 실행), --selftest (화면 없이 조정자 점검 후 종료), 없으면 실제 구현.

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
