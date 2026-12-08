import Foundation

public enum TextSanitizer {
    /// 줄바꿈과 제어 문자를 공백으로 바꾸고, 겹친 공백을 하나로 줄이고, 앞뒤를 다듬는다.
    /// 터미널에 붙여넣어도 명령이 실행되지 않게 하려는 것이다.
    public static func clean(_ text: String) -> String {
        let spaced = String(
            text.unicodeScalars.map { scalar -> Character in
                switch scalar.properties.generalCategory {
                case .control, .lineSeparator, .paragraphSeparator: return " "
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

/// 사용자 단어 교정표. 글자 그대로 일치하는 치환만 한다 (정규식 없음).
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
        // 긴 규칙을 먼저 맞춰 본다 ("깃허브 액션"이 "깃허브"보다 우선).
        let ordered = file.replacements.sorted { $0.from.count > $1.from.count }
        return ReplacementTable(rules: ordered)
    }

    /// 왼쪽부터 한 번만 훑는다. 치환된 결과는 다시 치환하지 않는다.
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

/// 글을 붙여넣을지, 복사만 할지, 아무것도 안 할지 정한다.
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
        if let expectedApp, let currentApp, expectedApp.pid != currentApp.pid {
            return .copiedOnly(.frontAppChanged)
        }
        return .pasted
    }

    /// 붙여넣은 뒤 원래 클립보드로 되돌릴지. 그 사이 다른 복사가 있었으면 되돌리지 않는다.
    public static func shouldRestoreClipboard(
        outcome: InsertionOutcome, changeCountAfterWrite: Int, currentChangeCount: Int
    ) -> Bool {
        outcome == .pasted && changeCountAfterWrite == currentChangeCount
    }
}

/// 최근 받아쓰기 목록. 메모리에만 둔다.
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
