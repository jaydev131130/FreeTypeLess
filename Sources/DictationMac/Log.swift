import os

public enum Log {
    private static let logger = Logger(subsystem: "io.github.jaydev131130.freetypeless", category: "app")

    public static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    public static func notice(_ message: String) {
        logger.notice("\(message, privacy: .public)")
    }

    public static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }
}
