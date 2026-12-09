import CryptoKit
import Foundation

enum ModelManifest {
    struct Entry {
        let path: String
        let size: Int
        let sha256: String
    }

    static let repository = "FluidInference/cohere-transcribe-2.0-nano-coreml"
    static let revision = "e662d2c9cf781c4a6303f023d99999e8acfcbe87"

    static let entries: [Entry] = [
        Entry(path: "cohere_decoder_cache_external_v3.mlmodelc/analytics/coremldata.bin", size: 243, sha256: "59e1059c7766ca10b1bb9117628781d57bbce5109e99dd43a8bef008ddcc62ad"),
        Entry(path: "cohere_decoder_cache_external_v3.mlmodelc/coremldata.bin", size: 1127, sha256: "4aee9019bf9be03b38543480feb7a76e01a415762bd96474f8f2f591705dd277"),
        Entry(path: "cohere_decoder_cache_external_v3.mlmodelc/metadata.json", size: 8727, sha256: "2b0cea92a591f7870656c67c443da500fd7fcaae1cdb9988f09d077533e8cf45"),
        Entry(path: "cohere_decoder_cache_external_v3.mlmodelc/model.mil", size: 198499, sha256: "664cb97f69c9385d15f3fec2d14dea3fb67bd0d69fed42cbcc83d88182a34d4f"),
        Entry(path: "cohere_decoder_cache_external_v3.mlmodelc/weights/weight.bin", size: 167981120, sha256: "466109cd7329c4c821a9dcd6fe100280aa07a64c7f2882a40788243d6403417f"),
        Entry(path: "cohere_encoder.mlmodelc/analytics/coremldata.bin", size: 243, sha256: "c150fc09c261bf8463ba41155267c03c19dbf2be7312077f32c618e26aee574d"),
        Entry(path: "cohere_encoder.mlmodelc/coremldata.bin", size: 540, sha256: "576fc238202d7677759121887a2fc97c904a330cafc08d40dbf77b4d83608769"),
        Entry(path: "cohere_encoder.mlmodelc/metadata.json", size: 2869, sha256: "f8514a5765b65fcb6851df62365d1d93b1f2399b587834039532d6e4bf3ee5de"),
        Entry(path: "cohere_encoder.mlmodelc/model.mil", size: 1301280, sha256: "2b6bcd7b39131ff3b87268781fdcaa14a8c13cef2fd6cb8b48500e23be20c5b8"),
        Entry(path: "cohere_encoder.mlmodelc/weights/weight.bin", size: 359977728, sha256: "6c7432dab450c7ada136c3b7efaceaac68cbddfba32c0cf664b07e79c8229475"),
        Entry(path: "vocab.json", size: 322131, sha256: "43439bf10b6818ed8df748a119abd0c8bd8d4d783baf5fa470d3a16903311076"),
    ]

    private static let chunkBytes = 1 << 20

    static func isIntact(in directory: URL) -> Bool {
        hasOnlyListedFiles(in: directory) && entries.allSatisfy { matches($0, in: directory) }
    }

    static func removeUnlistedFiles(in directory: URL) {
        let listed = Set(entries.map(\.path))
        for (path, url) in regularFilesAndLinks(in: directory) where !listed.contains(path) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func hasOnlyListedFiles(in directory: URL) -> Bool {
        let listed = Set(entries.map(\.path))
        return regularFilesAndLinks(in: directory).allSatisfy { listed.contains($0.path) }
    }

    private static func regularFilesAndLinks(in directory: URL) -> [(path: String, url: URL)] {
        let root = directory.resolvingSymlinksInPath().path
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        guard let walker = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: keys) else { return [] }
        var found: [(path: String, url: URL)] = []
        for case let url as URL in walker {
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isDirectory == true && values?.isSymbolicLink != true { continue }
            let full = url.path
            let relative = full.hasPrefix(root + "/") ? String(full.dropFirst(root.count + 1)) : full
            found.append((relative, url))
        }
        return found
    }

    private static func matches(_ entry: Entry, in directory: URL) -> Bool {
        let url = directory.appendingPathComponent(entry.path)
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
            attributes[.type] as? FileAttributeType == .typeRegular,
            (attributes[.size] as? NSNumber)?.intValue == entry.size
        else { return false }
        return sha256(of: url) == entry.sha256
    }

    private static func sha256(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try? handle.read(upToCount: chunkBytes), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
