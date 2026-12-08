import DictationCore
import Foundation

/// ~/Library/Application Support/Badasseugi/replacements.json 을 읽는다.
/// 파일 수정 시각이 바뀔 때만 다시 읽고, 깨진 파일이면 마지막 정상 표를 유지한다.
public final class ReplacementFileStore: @unchecked Sendable {
    private struct Cache {
        var modified: Date?
        var table = ReplacementTable.empty
        var error: ReplacementError?
    }

    private static let directoryPermissions = 0o700
    private static let filePermissions = 0o600
    private let lock = NSLock()
    private var cache = Cache()

    public init() {}

    public var fileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Badasseugi/replacements.json")
    }

    public func ensureSampleExists() {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: fileURL.path) else { return }
        do {
            try manager.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true,
                attributes: [.posixPermissions: Self.directoryPermissions])
            try Data(ReplacementTable.sampleJSON.utf8).write(to: fileURL, options: .atomic)
            try manager.setAttributes([.posixPermissions: Self.filePermissions], ofItemAtPath: fileURL.path)
        } catch {
            Log.error("단어 교정표 예시 파일을 만들지 못함")
        }
    }

    public func current() -> (table: ReplacementTable, error: ReplacementError?) {
        lock.lock()
        defer { lock.unlock() }
        let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        guard let modified = attributes?[.modificationDate] as? Date else {
            cache = Cache()
            return (.empty, nil)
        }
        if modified != cache.modified {
            cache = reload(modified: modified, size: (attributes?[.size] as? Int) ?? 0, previous: cache)
        }
        return (cache.table, cache.error)
    }

    private func reload(modified: Date, size: Int, previous: Cache) -> Cache {
        do {
            let table = try ReplacementTable.parse(try readCapped(size: size))
            return Cache(modified: modified, table: table, error: nil)
        } catch let error as ReplacementError {
            return Cache(modified: modified, table: previous.table, error: error)
        } catch {
            return Cache(modified: modified, table: previous.table, error: .invalidFormat)
        }
    }

    /// 크기 상한을 넘으면 읽지 않는다. 읽는 중 커진 경우도 상한+1바이트까지만 읽는다.
    private func readCapped(size: Int) throws -> Data {
        guard size <= ReplacementTable.maxFileBytes else { throw ReplacementError.fileTooLarge }
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        return try handle.read(upToCount: ReplacementTable.maxFileBytes + 1) ?? Data()
    }
}
