import AppKit
import SwiftUI

/// 설정 및 안내 창. 열 때마다 내용을 새로 만들고 닫으면 버려서, 닫힌 동안 1초 갱신이 돌지 않는다.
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
        // 메뉴 막대 앱(accessory)이라 직접 앞으로 가져와야 한다.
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
