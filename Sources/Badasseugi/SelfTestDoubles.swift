import DictationCore
import Foundation

@MainActor final class RecordingHUD: HUDPresenting {
    private(set) var calls: [(content: HUDContent, hideAfter: Double?)] = []

    var contents: [HUDContent] { calls.map(\.content) }
    var last: HUDContent? { calls.last?.content }

    func show(_ content: HUDContent, hideAfter: Double?) { calls.append((content, hideAfter)) }
    func updateLevel(_ level: Float) {}
}

final class TestClock {
    private(set) var current = Date(timeIntervalSince1970: 1_000)
    func advance(_ seconds: Double) { current = current.addingTimeInterval(seconds) }
}

struct StubbornTranscriber: Transcribing {
    let text: String
    let delaySeconds: Double

    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async { onState(.ready) }

    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
        return TranscriptionOutput(text: text, seconds: delaySeconds)
    }
}

struct NeverReadyTranscriber: Transcribing {
    static let fraction = 0.3

    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async {
        onState(.downloading(fraction: Self.fraction))
    }

    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        TranscriptionOutput(text: "", seconds: 0)
    }
}
