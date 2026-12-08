import AVFoundation
import ApplicationServices
import AppKit
import DictationCore

public final class SystemPermissions: PermissionProviding {
    // kAXTrustedCheckOptionPrompt 의 실제 키 문자열.
    private static let promptOptionKey = "AXTrustedCheckOptionPrompt"
    private static let paneURLs: [SettingsPane: String] = [
        .microphone: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone",
        .accessibility: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
    ]

    public init() {}

    public var microphone: PermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    public var accessibility: PermissionStatus {
        AXIsProcessTrusted() ? .granted : .denied
    }

    public func requestMicrophone() async -> PermissionStatus {
        _ = await AVCaptureDevice.requestAccess(for: .audio)
        return microphone
    }

    public func promptAccessibility() {
        _ = AXIsProcessTrustedWithOptions([Self.promptOptionKey: true] as CFDictionary)
    }

    public func openSettings(_ pane: SettingsPane) {
        guard let raw = Self.paneURLs[pane], let url = URL(string: raw) else { return }
        NSWorkspace.shared.open(url)
    }
}
