import DictationCore
import DictationEngine
import DictationMac
import Foundation

/// 앱이 쓰는 시스템 어댑터 묶음. 실제 구현은 통합 단계에서 live()가 채운다.
struct AppDependencies {
    let transcriber: any Transcribing
    let recorder: any AudioCapturing
    let hotkeys: any HotkeyMonitoring
    let inserter: any TextInserting
    let permissions: any PermissionProviding
    let frontApp: any FrontAppProviding
    let sounds: any SoundPlaying
    let settingsStore: any SettingsStoring
    /// 받아쓰기가 끝날 때마다 불러 최신 교정표를 읽는다. 오류가 있으면 마지막 정상 표와 함께 돌려준다.
    let loadReplacements: @MainActor () -> (table: ReplacementTable, error: ReplacementError?)
    /// 교정표 파일 위치. 없으면 메뉴 항목이 꺼진다.
    let replacementsFileURL: URL?
}

extension AppDependencies {
    private static let demoDelaySeconds: Double = 1.2

    /// 가짜 구현만으로 화면을 확인하기 위한 구성.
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

    /// 실제 마이크·단축키·붙여넣기·모델을 쓰는 구성.
    @MainActor static func live() -> AppDependencies {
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
