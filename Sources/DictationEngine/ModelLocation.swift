import Foundation

/// 모델 파일을 두는 곳. 이 사용자만 읽고 쓸 수 있게 한다.
public enum ModelLocation {
    private static let permissions = 0o700

    public static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Badasseugi/Models", isDirectory: true)
    }

    /// 폴더를 만들고 권한을 0700으로 맞춘다.
    static func ensureSecureDirectory() throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: permissions])
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: directory.path)
    }
}
