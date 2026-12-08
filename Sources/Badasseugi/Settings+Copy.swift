import DictationCore

/// 공유 값을 바꾸지 않고 한 항목만 다른 새 복사본을 만든다.
extension Settings {
    func with(
        hotkey: HotkeyPreset? = nil, trigger: TriggerMode? = nil, language: DictationLanguage? = nil,
        style: DictationStyle? = nil, appendTrailingSpace: Bool? = nil, soundsEnabled: Bool? = nil
    ) -> Settings {
        Settings(
            hotkey: hotkey ?? self.hotkey,
            trigger: trigger ?? self.trigger,
            language: language ?? self.language,
            style: style ?? self.style,
            appendTrailingSpace: appendTrailingSpace ?? self.appendTrailingSpace,
            soundsEnabled: soundsEnabled ?? self.soundsEnabled
        )
    }
}
