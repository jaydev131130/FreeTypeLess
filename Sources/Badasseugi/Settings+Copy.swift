import DictationCore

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
