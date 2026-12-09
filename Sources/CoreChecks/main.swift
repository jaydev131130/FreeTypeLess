import DictationCore
import Foundation

nonisolated(unsafe) var failures: [String] = []
nonisolated(unsafe) var total = 0

func check(_ name: String, _ condition: @autoclosure () -> Bool) {
    total += 1
    if !condition() { failures.append(name) }
}

let t0 = Date(timeIntervalSince1970: 1_000)
let editor = FrontApp(bundleID: "com.example.editor", pid: 100)
let other = FrontApp(bundleID: "com.example.chat", pid: 200)
let ready = DictationState(model: .ready)

func run(_ state: DictationState, _ events: [DictationEvent]) -> (DictationState, [DictationEffect]) {
    var current = state
    var effects: [DictationEffect] = []
    for event in events {
        let (next, produced) = DictationReducer.reduce(current, event)
        current = next
        effects = produced
    }
    return (current, effects)
}

let press = DictationEvent.hotkeyPressed(at: t0, frontApp: editor, microphone: .granted)

do {
    let (state, effects) = run(ready, [press])
    check("press starts recording", state.phase == .recording(startedAt: t0, frontApp: editor))
    check("press effects", effects == [.play(.start), .startRecording, .captureEscape(true), .showHUD(.recording, hideAfter: nil)])
}
do {
    let (state, effects) = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(2))])
    check("release transcribes", state.phase == .transcribing(frontApp: editor))
    check("release effects", effects == [.stopRecordingAndTranscribe, .play(.stop), .showHUD(.transcribing, hideAfter: nil)])
}
do {
    let (state, effects) = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(0.1))])
    check("short tap returns to idle", state.phase == .idle)
    check("short tap cancels with hint", effects == [.cancelRecording, .captureEscape(false), .showHUD(.tooShort, hideAfter: HUDDuration.notice)])
}
do {
    let (state, effects) = run(ready, [press, press])
    check("key repeat ignored in hold mode", state.phase == .recording(startedAt: t0, frontApp: editor) && effects.isEmpty)
}
do {
    let (state, effects) = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(2)), press])
    check("press while transcribing ignored", state.phase == .transcribing(frontApp: editor) && effects.isEmpty)
}

do {
    let toggle = DictationState(model: .ready, settings: Settings(trigger: .toggle))
    let (afterRelease, releaseEffects) = run(toggle, [press, .hotkeyReleased(at: t0.addingTimeInterval(0.1))])
    check("toggle ignores release", afterRelease.phase == .recording(startedAt: t0, frontApp: editor) && releaseEffects.isEmpty)
    let second = DictationEvent.hotkeyPressed(at: t0.addingTimeInterval(3), frontApp: other, microphone: .granted)
    let (state, _) = run(toggle, [press, second])
    check("toggle second press stops, keeps original app", state.phase == .transcribing(frontApp: editor))
}

do {
    let (state, effects) = run(DictationState(model: .downloading(fraction: 0.4)), [press])
    check("not ready does not record", state.phase == .idle)
    check("not ready shows progress", effects == [.showHUD(.modelPreparing(.downloading(fraction: 0.4)), hideAfter: HUDDuration.notice)])
}
do {
    let denied = DictationEvent.hotkeyPressed(at: t0, frontApp: editor, microphone: .denied)
    let (state, effects) = run(ready, [denied])
    check("mic denied opens settings", state.phase == .idle && effects.contains(.openSettings(.microphone)))
    let unknown = DictationEvent.hotkeyPressed(at: t0, frontApp: editor, microphone: .notDetermined)
    let (_, askEffects) = run(ready, [unknown])
    check("mic undetermined asks", askEffects.first == .requestMicrophone)
}

do {
    let (state, effects) = run(ready, [press, .escapePressed])
    check("escape cancels recording", state.phase == .idle && effects.first == .cancelRecording && effects.contains(.captureEscape(false)))
    let (state2, effects2) = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(2)), .escapePressed])
    check("escape cancels transcription", state2.phase == .idle && effects2.first == .cancelTranscription)
    let (state3, effects3) = run(state2, [.transcriptionFinished(text: "늦게 온 결과")])
    check("late result after cancel is dropped", state3.phase == .idle && effects3.isEmpty && state3.history.items.isEmpty)
    let (_, idleEffects) = run(ready, [.escapePressed])
    check("escape while idle does nothing", idleEffects.isEmpty)
}
do {
    let (state, effects) = run(ready, [press, .maxDurationReached])
    check("limit transcribes instead of discarding", state.phase == .transcribing(frontApp: editor) && effects.first == .stopRecordingAndTranscribe)
    let (state2, effects2) = run(ready, [press, .recorderFailed(.noInputDevice)])
    check("recorder failure", state2.phase == .idle && effects2.contains(.showHUD(.noInputDevice, hideAfter: HUDDuration.long)))
    let (state3, effects3) = run(ready, [press, .systemWillSleep])
    check("sleep discards recording", state3.phase == .idle && effects3.first == .cancelRecording)
    let (state4, effects4) = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(2)), .transcriptionFailed])
    check("transcription failure", state4.phase == .idle && effects4.contains(.showHUD(.failed, hideAfter: HUDDuration.long)))
}

let transcribing = run(ready, [press, .hotkeyReleased(at: t0.addingTimeInterval(2))]).0
do {
    let (state, effects) = run(transcribing, [.transcriptionFinished(text: "  안녕하세요.\nrm -rf /\n ")])
    let expected = InsertionRequest(text: "안녕하세요. rm -rf /", expectedApp: editor, appendTrailingSpace: true)
    check("result is sanitized and inserted", effects == [.captureEscape(false), .insert(expected)])
    check("result added to history", state.phase == .idle && state.history.items == ["안녕하세요. rm -rf /"])
    let (_, empty) = run(transcribing, [.transcriptionFinished(text: " \n ")])
    check("empty result shows no speech", empty == [.captureEscape(false), .showHUD(.noSpeech, hideAfter: HUDDuration.notice)])
}
do {
    check("pasted shows done", run(ready, [.inserted(.pasted)]).1 == [.showHUD(.done, hideAfter: HUDDuration.brief)])
    check("late paste result does not cover a new recording", run(ready, [press, .inserted(.pasted)]).1.isEmpty)
    check("copy only shows reason", run(ready, [.inserted(.copiedOnly(.secureInput))]).1 == [.showHUD(.copiedOnly(.secureInput), hideAfter: HUDDuration.long)])
}
do {
    let quiet = DictationState(model: .ready, settings: Settings(soundsEnabled: false))
    check("sounds can be disabled", !run(quiet, [press]).1.contains(.play(.start)))
    let changed = Settings(hotkey: .optionSpace)
    let (state, effects) = run(ready, [.settingsChanged(changed)])
    check("hotkey change rebinds and saves", state.settings == changed && effects == [.registerHotkey(.optionSpace), .saveSettings(changed)])
    let sameKey = Settings(language: .english)
    check("other setting change only saves", run(ready, [.settingsChanged(sameKey)]).1 == [.saveSettings(sameKey)])
    check("model state stored", run(ready, [.modelStateChanged(.failed)]).0.model == .failed)
}

check("sanitizer removes controls", TextSanitizer.clean("a\tb\u{0007}c\r\nd\u{2028}e") == "a b c d e")
check("sanitizer removes invisible format characters", TextSanitizer.clean("ab\u{202E}cd\u{200B}ef\u{FEFF}") == "abcdef")
check("sanitizer keeps joiners used inside words and emoji", TextSanitizer.clean("a\u{200D}b\u{200C}c") == "a\u{200D}b\u{200C}c")
check("sanitizer keeps korean and punctuation", TextSanitizer.clean("  회의는 3시입니다!  ") == "회의는 3시입니다!")
do {
    let json = #"{"replacements":[{"from":"깃허브","to":"GitHub"},{"from":"깃허브 액션","to":"GitHub Actions"},{"from":"a","to":"aa"}]}"#
    let table = try ReplacementTable.parse(Data(json.utf8))
    check("longest rule wins", table.apply(to: "깃허브 액션과 깃허브") == "GitHub Actions과 GitHub")
    check("single pass does not re-expand", table.apply(to: "aaa") == "aaaaaa")
    check("empty table is identity", ReplacementTable.empty.apply(to: "그대로") == "그대로")
    check("sample file parses", (try? ReplacementTable.parse(Data(ReplacementTable.sampleJSON.utf8)))?.rules.count == 2)
} catch {
    check("replacement table parses", false)
}
func parseError(_ json: String) -> ReplacementError? {
    do {
        _ = try ReplacementTable.parse(Data(json.utf8))
        return nil
    } catch { return error as? ReplacementError }
}
check("malformed json rejected", parseError("{oops") == .invalidFormat)
check("empty from rejected", parseError(#"{"replacements":[{"from":"","to":"x"}]}"#) == .emptyFrom)
check("long rule rejected", parseError(#"{"replacements":[{"from":"\#(String(repeating: "가", count: 201))","to":"x"}]}"#) == .ruleTooLong)
check("oversized file rejected", parseError(String(repeating: " ", count: ReplacementTable.maxFileBytes + 1)) == .fileTooLarge)
let manyRules = (0...ReplacementTable.maxRules).map { #"{"from":"k\#($0)","to":"v"}"# }.joined(separator: ",")
check("too many rules rejected", parseError(#"{"replacements":[\#(manyRules)]}"#) == .tooManyRules)

func decide(_ text: String = "글", access: PermissionStatus = .granted, current: FrontApp? = editor, secure: Bool = false) -> InsertionOutcome {
    InsertionPolicy.decide(text: text, accessibility: access, expectedApp: editor, currentApp: current, secureInputActive: secure)
}
check("paste when all good", decide() == .pasted)
check("empty text does nothing", decide("") == .nothing)
check("no accessibility copies only", decide(access: .denied) == .copiedOnly(.noAccessibility))
check("front app changed copies only", decide(current: other) == .copiedOnly(.frontAppChanged))
check("secure input copies only", decide(secure: true) == .copiedOnly(.secureInput))
check("unknown current app copies only", decide(current: nil) == .copiedOnly(.frontAppChanged))
check("unknown expected app copies only", InsertionPolicy.decide(text: "글", accessibility: .granted, expectedApp: nil, currentApp: editor, secureInputActive: false) == .copiedOnly(.frontAppChanged))
check("restore when untouched", InsertionPolicy.shouldRestoreClipboard(outcome: .pasted, changeCountAfterWrite: 5, currentChangeCount: 5))
check("no restore after another copy", !InsertionPolicy.shouldRestoreClipboard(outcome: .pasted, changeCountAfterWrite: 5, currentChangeCount: 6))
check("no restore when copy only", !InsertionPolicy.shouldRestoreClipboard(outcome: .copiedOnly(.secureInput), changeCountAfterWrite: 5, currentChangeCount: 5))

let history = (1...12).reduce(History()) { $0.adding("글 \($1)") }
check("history keeps newest ten", history.items.count == 10 && history.items.first == "글 12" && history.items.last == "글 3")
check("history ignores empty", History().adding("").items.isEmpty)
check("settings round trip", Settings.decode(Settings(hotkey: .controlOptionR, trigger: .toggle).encoded()) == Settings(hotkey: .controlOptionR, trigger: .toggle))
check("broken settings fall back", Settings.decode(Data("x".utf8)) == .default && Settings.decode(nil) == .default)
check("default hotkey is fn", Settings.default.hotkey == .fn && HotkeyPreset.fn.kind == .modifierOnly(keyCode: 63) && HotkeyPreset.fn.needsAccessibility)
check("right modifiers", HotkeyPreset.rightOption.kind == .modifierOnly(keyCode: 61) && HotkeyPreset.rightCommand.kind == .modifierOnly(keyCode: 54))
check("combination hotkeys", HotkeyPreset.optionSpace.kind == .combination(keyCode: 49, carbonModifiers: 0x0800) && HotkeyPreset.controlOptionD.kind == .combination(keyCode: 2, carbonModifiers: 0x1800) && !HotkeyPreset.controlOptionD.needsAccessibility)
do {
    let (state, effects) = run(ready, [press, .hotkeyInterrupted])
    check("fn chord cancels silently", state.phase == .idle && effects == [.cancelRecording, .captureEscape(false), .showHUD(.cancelled, hideAfter: 0)])
    check("interrupt while idle does nothing", run(ready, [.hotkeyInterrupted]).1.isEmpty)
}
check("silence detection", RecordedAudio(samples: [0, 0], peakLevel: 0.001).isSilent && !RecordedAudio(samples: [0.2], peakLevel: 0.2).isSilent && RecordedAudio(samples: [], peakLevel: 1).isSilent)
check("audio seconds", RecordedAudio(samples: Array(repeating: 0, count: 32_000), peakLevel: 0).seconds == 2)
check("messages exist", HUDContent.modelPreparing(.downloading(fraction: 0.256)).text == "모델 내려받는 중 26%" && !HUDContent.copiedOnly(.frontAppChanged).text.isEmpty)
check("hotkey summary", AppText.hotkeySummary(.default) == "Fn (🌐) · 누르는 동안 녹음")

if failures.isEmpty {
    print("CoreChecks: \(total)개 모두 통과")
} else {
    print("CoreChecks: \(total)개 중 \(failures.count)개 실패")
    failures.forEach { print("  ✗ \($0)") }
    exit(1)
}
