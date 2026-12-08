import AppKit
import DictationCore

/// 상태별 메뉴 막대 아이콘 (SF Symbols).
enum StatusIcon {
    static func image(phase: Phase, model: ModelState) -> NSImage? {
        let (name, tint) = descriptor(phase: phase, model: model)
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: AppText.appName) else { return nil }
        guard let tint else {
            base.isTemplate = true
            return base
        }
        let colored = base.withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [tint]))
        colored?.isTemplate = false
        return colored
    }

    private static func descriptor(phase: Phase, model: ModelState) -> (String, NSColor?) {
        switch phase {
        case .recording: return ("record.circle.fill", .systemRed)
        case .transcribing: return ("waveform", nil)
        case .idle: return model == .ready ? ("mic", nil) : ("arrow.down.circle", nil)
        }
    }
}
