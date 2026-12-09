import DictationCore
import DictationEngine
import DictationMac
import Foundation

struct AppDependencies {
    let transcriber: any Transcribing
    let recorder: any AudioCapturing
    let hotkeys: any HotkeyMonitoring
    let inserter: any TextInserting
    let permissions: any PermissionProviding
    let frontApp: any FrontAppProviding
    let sounds: any SoundPlaying
    let settingsStore: any SettingsStoring
    let loadReplacements: @MainActor () -> (table: ReplacementTable, error: ReplacementError?)
    let replacementsFileURL: URL?
}

extension AppDependencies {
    private static let demoDelaySeconds: Double = 1.2

    @MainActor static func demo() -> AppDependencies {
        AppDependencies(
            transcriber: FakeTranscriber(delaySeconds: demoDelaySeconds),
            recorder: FakeRecorder(),
            hotkeys: FakeHotkeys(),
            inserter: FakeInserter(),
            permissions: FakePermissions(),
            frontApp: FakeFrontApp(),
            sounds: FakeSounds(),
            settingsStore: InMemorySettingsStore(),
            loadReplacements: { (ReplacementTable.empty, nil) },
            replacementsFileURL: nil
        )
    }

    @MainActor static func live() -> AppDependencies {
        LegacySupportFolder.migrateIfNeeded()
        let permissions = SystemPermissions()
        let frontApp = WorkspaceFrontApp()
        let replacements = ReplacementFileStore()
        replacements.ensureSampleExists()
        return AppDependencies(
            transcriber: NanoTranscriber(),
            recorder: MicRecorder(),
            hotkeys: SystemHotkeyMonitor(),
            inserter: PasteInserter(permissions: permissions, frontApp: frontApp),
            permissions: permissions,
            frontApp: frontApp,
            sounds: SystemSounds(),
            settingsStore: UserDefaultsSettingsStore(),
            loadReplacements: { replacements.current() },
            replacementsFileURL: replacements.fileURL
        )
    }
}
