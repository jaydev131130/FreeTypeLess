import AppKit
import DictationCore

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let modelGraceSeconds: Double = 1.5

    private let dependencies: AppDependencies
    private var coordinator: AppCoordinator?
    private var statusItem: StatusItemController?
    private var onboarding: OnboardingWindowController?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        EditMenu.install()
        let coordinator = AppCoordinator(dependencies: dependencies, hud: HUDPanelController())
        let onboarding = OnboardingWindowController(coordinator: coordinator)
        self.coordinator = coordinator
        self.onboarding = onboarding
        statusItem = StatusItemController(coordinator: coordinator) { onboarding.show() }
        coordinator.start()
        openGuideIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }

    private func openGuideIfNeeded() {
        let permissions = dependencies.permissions
        if permissions.microphone != .granted || permissions.accessibility != .granted
            || coordinator?.globeKeyConflict == true {
            onboarding?.show()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.modelGraceSeconds) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.coordinator?.state.model != .ready else { return }
                self.onboarding?.show()
            }
        }
    }
}
