import DictationCore
import DictationEngine
import FluidAudio
import Foundation

// 엔진 end-to-end 확인용: 오디오 파일 -> 글. 글만 stdout, 나머지는 stderr.

struct CLIFailure: Error { let message: String }

struct Options {
    var path = ""
    var language = DictationLanguage.korean
    var style = DictationStyle.clean
    var replacementsPath: String?
}

let usage = "사용법: DictateCLI <오디오 파일> [--language ko|en|auto] [--style clean|verbatim] [--replacements <json 파일>]"

func log(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }

func parseOptions(_ args: [String]) throws -> Options {
    var options = Options()
    var rest = args[...]
    while let arg = rest.popFirst() {
        switch arg {
        case "--language":
            switch rest.popFirst() {
            case "ko": options.language = .korean
            case "en": options.language = .english
            case "auto": options.language = .auto
            default: throw CLIFailure(message: "--language 값은 ko, en, auto 중 하나여야 합니다")
            }
        case "--style":
            switch rest.popFirst() {
            case "clean": options.style = .clean
            case "verbatim": options.style = .verbatim
            default: throw CLIFailure(message: "--style 값은 clean, verbatim 중 하나여야 합니다")
            }
        case "--replacements":
            guard let value = rest.popFirst() else { throw CLIFailure(message: "--replacements 뒤에 파일 경로가 필요합니다") }
            options.replacementsPath = value
        default:
            guard options.path.isEmpty, !arg.hasPrefix("--") else { throw CLIFailure(message: usage) }
            options.path = arg
        }
    }
    guard !options.path.isEmpty else { throw CLIFailure(message: usage) }
    return options
}

func loadTable(_ path: String?) throws -> ReplacementTable {
    guard let path else { return .empty }
    do {
        let size = (try FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
        guard size <= ReplacementTable.maxFileBytes else { throw ReplacementError.fileTooLarge }
        return try ReplacementTable.parse(try Data(contentsOf: URL(fileURLWithPath: path)))
    } catch let error as ReplacementError {
        throw CLIFailure(message: error.message)
    } catch {
        throw CLIFailure(message: "단어 교정표 파일을 읽을 수 없습니다: \(path)")
    }
}

func loadSamples(_ path: String) throws -> [Float] {
    guard FileManager.default.fileExists(atPath: path) else {
        throw CLIFailure(message: "오디오 파일을 찾을 수 없습니다: \(path)")
    }
    do {
        return try AudioConverter().resampleAudioFile(URL(fileURLWithPath: path))
    } catch {
        throw CLIFailure(message: "오디오 파일을 읽을 수 없습니다: \(path)")
    }
}

func prepareModel(_ transcriber: NanoTranscriber) async throws {
    let box = LastState()
    await transcriber.prepare { state in
        if box.update(state) { log(state.statusText) }
    }
    guard box.last == .ready else { throw CLIFailure(message: "모델을 준비하지 못했습니다") }
}

/// 같은 상태 문구를 반복해 찍지 않으려는 보관함.
final class LastState: @unchecked Sendable {
    private let lock = NSLock()
    private var state: ModelState = .notReady
    private var lastText = ""
    var last: ModelState { lock.withLock { state } }

    func update(_ new: ModelState) -> Bool {
        lock.withLock {
            state = new
            let isNew = new.statusText != lastText && !isDownloadStep(new)
            lastText = new.statusText
            return isNew
        }
    }

    private func isDownloadStep(_ state: ModelState) -> Bool {
        if case let .downloading(fraction) = state { return fraction > 0 && fraction < 1 }
        return false
    }
}

func run() async throws {
    let options = try parseOptions(Array(CommandLine.arguments.dropFirst()))
    let table = try loadTable(options.replacementsPath)
    let samples = try loadSamples(options.path)
    let transcriber = NanoTranscriber()
    let prepareStart = Date()
    try await prepareModel(transcriber)
    log(String(format: "모델 준비 %.2f초", Date().timeIntervalSince(prepareStart)))
    let audio = RecordedAudio(samples: samples, peakLevel: samples.map { abs($0) }.max() ?? 0)
    let output = try await transcriber.transcribe(
        TranscriptionRequest(audio: audio, language: options.language, style: options.style))
    log(String(format: "오디오 %.1f초 -> 변환 %.2f초", audio.seconds, output.seconds))
    print(TextSanitizer.clean(table.apply(to: output.text)))
}

do {
    try await run()
} catch let failure as CLIFailure {
    log("오류: \(failure.message)")
    exit(1)
} catch {
    log("오류: 받아쓰기에 실패했습니다")
    exit(1)
}
