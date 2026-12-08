import AppKit
import DictationCore

/// 클립보드의 모든 항목을 모든 타입째로 담아 두었다가 되돌린다.
/// 지연 제공(promise) 타입이 있거나 너무 크면 만들지 않는다 (init이 nil).
struct PasteboardSnapshot {
    private static let dynamicPrefix = "dyn."
    private static let promisedFileURL = "com.apple.pasteboard.promised-file-url"
    private static let filePromiseMarker = "FilePromise"

    private let items: [[(type: NSPasteboard.PasteboardType, data: Data)]]

    init?(of pasteboard: NSPasteboard) {
        var total = 0
        var collected: [[(type: NSPasteboard.PasteboardType, data: Data)]] = []
        for item in pasteboard.pasteboardItems ?? [] {
            var entries: [(type: NSPasteboard.PasteboardType, data: Data)] = []
            for type in item.types {
                if Self.isPromise(type.rawValue) { return nil }
                if type.rawValue.hasPrefix(Self.dynamicPrefix) { continue }
                guard let data = item.data(forType: type) else { continue }
                total += data.count
                if total > Limits.clipboardSnapshotMaxBytes { return nil }
                entries.append((type, data))
            }
            collected.append(entries)
        }
        items = collected
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let restored = items.map { entries -> NSPasteboardItem in
            let item = NSPasteboardItem()
            entries.forEach { item.setData($0.data, forType: $0.type) }
            return item
        }
        if !restored.isEmpty { pasteboard.writeObjects(restored) }
    }

    private static func isPromise(_ name: String) -> Bool {
        name == promisedFileURL || name.contains(filePromiseMarker)
    }
}
