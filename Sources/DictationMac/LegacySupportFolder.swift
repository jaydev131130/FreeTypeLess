import Foundation

public enum LegacySupportFolder {
    private static let oldName = "Badasseugi"
    private static let newName = "FreeTypeLess"

    public static func migrateIfNeeded() {
        let manager = FileManager.default
        guard let support = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let old = support.appendingPathComponent(oldName, isDirectory: true)
        let new = support.appendingPathComponent(newName, isDirectory: true)
        guard manager.fileExists(atPath: old.path), !manager.fileExists(atPath: new.path) else { return }
        do {
            try manager.moveItem(at: old, to: new)
            Log.notice("이전 지원 폴더를 옮김")
        } catch {
            Log.error("이전 지원 폴더를 옮기지 못함")
        }
    }
}
