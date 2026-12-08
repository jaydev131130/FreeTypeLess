import AppKit
import DictationCore
import SwiftUI

private final class NonKeyPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 포커스를 가져가지 않는 화면 아래 알약 표시.
@MainActor final class HUDPanelController: HUDPresenting {
    private static let cornerRadius: CGFloat = 18
    private static let bottomMargin: CGFloat = 24

    private let model = HUDModel()
    private let panel: NSPanel
    private let host: NSHostingView<HUDView>
    private var hideTask: Task<Void, Never>?

    init() {
        host = NSHostingView(rootView: HUDView(model: model))
        panel = NonKeyPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        configurePanel()
    }

    private func configurePanel() {
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = makeBackground()
    }

    private func makeBackground() -> NSView {
        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.appearance = NSAppearance(named: .vibrantDark)
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = Self.cornerRadius
        background.layer?.masksToBounds = true
        host.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            host.topAnchor.constraint(equalTo: background.topAnchor),
            host.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
        return background
    }

    // MARK: - HUDPresenting

    func show(_ content: HUDContent, hideAfter: Double?) {
        hideTask?.cancel()
        hideTask = nil
        if let hideAfter, hideAfter <= 0 {
            panel.orderOut(nil)
            model.update(content: content)
            return
        }
        model.update(content: content)
        host.layoutSubtreeIfNeeded()
        position(size: host.fittingSize)
        panel.orderFrontRegardless()
        if let hideAfter { scheduleHide(after: hideAfter) }
    }

    func updateLevel(_ level: Float) {
        model.update(level: level)
    }

    private func scheduleHide(after seconds: Double) {
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.panel.orderOut(nil)
        }
    }

    /// 마우스가 있는 화면의 Dock 위 가운데. 보일 때마다 다시 계산한다.
    private func position(size: NSSize) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let origin = NSPoint(x: area.midX - size.width / 2, y: area.minY + Self.bottomMargin)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }
}
