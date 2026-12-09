import AppKit
import SwiftUI

@MainActor final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private static let initialHeight: CGFloat = 640
    private let coordinator: AppCoordinator
    private var window: NSWindow?

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    func show() {
        let target = window ?? makeWindow()
        window = target
        target.contentView = NSHostingView(rootView: OnboardingView(coordinator: coordinator))
        target.center()
        NSApp.activate(ignoringOtherApps: true)
        target.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let made = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: OnboardingView.width, height: Self.initialHeight),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        made.title = UIText.windowTitle
        made.isReleasedWhenClosed = false
        made.delegate = self
        return made
    }

    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
    }
}
