import os

/// 상태·시간·길이만 남긴다. 받아쓴 글과 오디오는 절대 남기지 않는다.
public enum Log {
    private static let logger = Logger(subsystem: "local.badasseugi", category: "app")

    public static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    /// 나중에 `log show`로 볼 수 있게 디스크에 남는 수준.
    public static func notice(_ message: String) {
        logger.notice("\(message, privacy: .public)")
    }

    public static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }
}
