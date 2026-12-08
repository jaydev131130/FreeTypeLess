import AppKit
import Combine
import DictationCore

/// 메뉴 막대 아이콘과 메뉴. 메뉴는 열릴 때마다 새로 만든다 (SwiftUI MenuBarExtra는 쓰지 않는다).
@MainActor final class StatusItemController: NSObject, NSMenuDelegate {
    private let coordinator: AppCoordinator
    private let openGuide: () -> Void
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var subscription: AnyCancellable?

    init(coordinator: AppCoordinator, openGuide: @escaping () -> Void) {
        self.coordinator = coordinator
        self.openGuide = openGuide
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        updateIcon(coordinator.state)
        subscription = coordinator.$state.sink { [weak self] state in
            MainActor.assumeIsolated { self?.updateIcon(state) }
        }
    }

    private func updateIcon(_ state: DictationState) {
        item.button?.image = StatusIcon.image(phase: state.phase, model: state.model)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        coordinator.refreshAccessibility()
        coordinator.refreshReplacements()
        let built = MenuBuilder(coordinator: coordinator, openGuide: openGuide).build()
        menu.removeAllItems()
        while let next = built.items.first {
            built.removeItem(next)
            menu.addItem(next)
        }
    }
}
