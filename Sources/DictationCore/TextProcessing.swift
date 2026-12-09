import Foundation

public enum TextSanitizer {
    private static let joiners: Set<Unicode.Scalar> = ["\u{200C}", "\u{200D}"]

    public static func clean(_ text: String) -> String {
        let spaced = String(
            text.unicodeScalars.compactMap { scalar -> Character? in
                switch scalar.properties.generalCategory {
                case .control, .lineSeparator, .paragraphSeparator: return " "
                case .format: return joiners.contains(scalar) ? Character(scalar) : nil
                default: return Character(scalar)
                }
            })
        return spaced.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }
}

public struct ReplacementRule: Sendable, Codable, Equatable {
    public let from: String
    public let to: String

    public init(from: String, to: String) {
        self.from = from
        self.to = to
    }
}

public enum ReplacementError: Error, Sendable, Equatable {
    case fileTooLarge
    case invalidFormat
    case tooManyRules
    case ruleTooLong
    case emptyFrom
}

public struct ReplacementTable: Sendable, Equatable {
    public static let maxFileBytes = 256 * 1024
    public static let maxRules = 1_000
    public static let maxRuleLength = 200

    public static let empty = ReplacementTable(rules: [])
    public static let sampleJSON = """
        {
          "replacements": [
            { "from": "리드미", "to": "README" },
            { "from": "깃허브", "to": "GitHub" }
          ]
        }

        """

    public let rules: [ReplacementRule]

    private struct File: Codable { let replacements: [ReplacementRule] }

    public static func parse(_ data: Data) throws -> ReplacementTable {
        guard data.count <= maxFileBytes else { throw ReplacementError.fileTooLarge }
        guard let file = try? JSONDecoder().decode(File.self, from: data) else {
            throw ReplacementError.invalidFormat
        }
        guard file.replacements.count <= maxRules else { throw ReplacementError.tooManyRules }
        for rule in file.replacements {
            guard !rule.from.isEmpty else { throw ReplacementError.emptyFrom }
            guard rule.from.count <= maxRuleLength, rule.to.count <= maxRuleLength else {
                throw ReplacementError.ruleTooLong
            }
        }
        let ordered = file.replacements.sorted { $0.from.count > $1.from.count }
        return ReplacementTable(rules: ordered)
    }

    public func apply(to text: String) -> String {
        guard !rules.isEmpty else { return text }
        var output = ""
        var rest = Substring(text)
        while let first = rest.first {
            if let rule = rules.first(where: { rest.hasPrefix($0.from) }) {
                output += rule.to
                rest = rest.dropFirst(rule.from.count)
            } else {
                output.append(first)
                rest = rest.dropFirst()
            }
        }
        return output
    }
}

public enum InsertionPolicy {
    public static func decide(
        text: String,
        accessibility: PermissionStatus,
        expectedApp: FrontApp?,
        currentApp: FrontApp?,
        secureInputActive: Bool
    ) -> InsertionOutcome {
        guard !text.isEmpty else { return .nothing }
        guard accessibility == .granted else { return .copiedOnly(.noAccessibility) }
        guard !secureInputActive else { return .copiedOnly(.secureInput) }
        guard let expectedApp, let currentApp, expectedApp.pid == currentApp.pid else {
            return .copiedOnly(.frontAppChanged)
        }
        return .pasted
    }

    public static func shouldRestoreClipboard(
        outcome: InsertionOutcome, changeCountAfterWrite: Int, currentChangeCount: Int
    ) -> Bool {
        outcome == .pasted && changeCountAfterWrite == currentChangeCount
    }
}

public struct History: Sendable, Equatable {
    public let items: [String]

    public init(items: [String] = []) {
        self.items = items
    }

    public func adding(_ text: String) -> History {
        guard !text.isEmpty else { return self }
        return History(items: Array(([text] + items).prefix(Limits.historyCount)))
    }
}
