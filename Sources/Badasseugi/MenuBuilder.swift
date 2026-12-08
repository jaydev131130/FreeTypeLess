import AppKit
import DictationCore
import Foundation

/// 현재 상태로 메뉴를 새로 만든다. 상태를 바꾸는 일은 coordinator.send로만 한다.
@MainActor struct MenuBuilder {
    private static let historyTitleLimit = 40

    let coordinator: AppCoordinator
    let openGuide: () -> Void

    func build() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let state = coordinator.state
        menu.addItem(disabled(AppText.hotkeySummary(state.settings)))
        menu.addItem(disabled(statusText(state)))
        addWarnings(to: menu)
        menu.addItem(.separator())
        menu.addItem(recentItem(state.history))
        menu.addItem(settingsItem(state.settings))
        menu.addItem(replacementsItem())
        menu.addItem(ActionMenuItem(title: UIText.openGuide, handler: openGuide))
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem(title: UIText.quit, keyEquivalent: "q") { NSApp.terminate(nil) })
        return menu
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func statusText(_ state: DictationState) -> String {
        switch state.phase {
        case .recording: return UIText.recordingStatus
        case .transcribing: return UIText.transcribingStatus
        case .idle: return state.model.statusText
        }
    }

    // MARK: - 경고

    private func addWarnings(to menu: NSMenu) {
        let permissions = coordinator.dependencies.permissions
        switch coordinator.hotkeyRegistration {
        case .failed: menu.addItem(disabled(UIText.hotkeyFailed))
        case .needsAccessibility: menu.addItem(disabled(UIText.hotkeyNeedsAccessibility))
        case .registered, .none: break
        }
        if permissions.accessibility != .granted {
            menu.addItem(disabled(UIText.accessibilityMissing))
            menu.addItem(ActionMenuItem(title: UIText.openAccessibilitySettings) { permissions.openSettings(.accessibility) })
        }
        if permissions.microphone == .denied {
            menu.addItem(disabled(UIText.microphoneDenied))
            menu.addItem(ActionMenuItem(title: UIText.openMicrophoneSettings) { permissions.openSettings(.microphone) })
        }
        if coordinator.globeKeyConflict {
            menu.addItem(disabled(UIText.globeKeyWarning))
            menu.addItem(ActionMenuItem(title: UIText.openKeyboardSettings) { GlobeKeySetting.openKeyboardSettings() })
        }
        if let error = coordinator.replacementError { menu.addItem(disabled(error.message)) }
    }

    // MARK: - 최근 받아쓰기, 교정표

    private func recentItem(_ history: History) -> NSMenuItem {
        let parent = NSMenuItem(title: UIText.recentMenu, action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        if history.items.isEmpty { submenu.addItem(disabled(UIText.recentEmpty)) }
        let inserter = coordinator.dependencies.inserter
        for text in history.items {
            submenu.addItem(ActionMenuItem(title: Self.truncated(text)) { inserter.copyOnly(text) })
        }
        parent.submenu = submenu
        return parent
    }

    static func truncated(_ text: String) -> String {
        text.count > historyTitleLimit ? String(text.prefix(historyTitleLimit)) + "…" : text
    }

    private func replacementsItem() -> NSMenuItem {
        let url = coordinator.dependencies.replacementsFileURL
        let item = ActionMenuItem(title: UIText.openReplacements) {
            if let url { NSWorkspace.shared.open(url) }
        }
        item.isEnabled = url != nil
        return item
    }

    // MARK: - 설정 하위 메뉴

    private func settingsItem(_ settings: Settings) -> NSMenuItem {
        let parent = NSMenuItem(title: UIText.settingsMenu, action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        submenu.addItem(group(UIText.hotkeyGroup, HotkeyPreset.allCases, settings.hotkey, \.display) { settings.with(hotkey: $0) })
        submenu.addItem(group(UIText.triggerGroup, TriggerMode.allCases, settings.trigger, \.label) { settings.with(trigger: $0) })
        submenu.addItem(group(UIText.languageGroup, DictationLanguage.allCases, settings.language, \.label) { settings.with(language: $0) })
        submenu.addItem(group(UIText.styleGroup, DictationStyle.allCases, settings.style, \.label) { settings.with(style: $0) })
        submenu.addItem(.separator())
        submenu.addItem(toggle(UIText.appendSpace, settings.appendTrailingSpace) { settings.with(appendTrailingSpace: $0) })
        submenu.addItem(toggle(UIText.sounds, settings.soundsEnabled) { settings.with(soundsEnabled: $0) })
        parent.submenu = submenu
        return parent
    }

    private func group<Value: Equatable>(
        _ title: String, _ values: [Value], _ current: Value, _ label: KeyPath<Value, String>,
        change: @escaping (Value) -> Settings
    ) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for value in values {
            submenu.addItem(ActionMenuItem(title: value[keyPath: label], checked: value == current) { [coordinator] in
                coordinator.send(.settingsChanged(change(value)))
            })
        }
        parent.submenu = submenu
        return parent
    }

    private func toggle(_ title: String, _ isOn: Bool, change: @escaping (Bool) -> Settings) -> NSMenuItem {
        ActionMenuItem(title: title, checked: isOn) { [coordinator] in
            coordinator.send(.settingsChanged(change(!isOn)))
        }
    }
}
