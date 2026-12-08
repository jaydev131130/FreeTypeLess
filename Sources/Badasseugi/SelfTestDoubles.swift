import DictationCore
import Foundation

/// 호출을 기록만 하는 HUD. 창을 만들지 않는다.
@MainActor final class RecordingHUD: HUDPresenting {
    private(set) var calls: [(content: HUDContent, hideAfter: Double?)] = []

    var contents: [HUDContent] { calls.map(\.content) }
    var last: HUDContent? { calls.last?.content }

    func show(_ content: HUDContent, hideAfter: Double?) { calls.append((content, hideAfter)) }
    func updateLevel(_ level: Float) {}
}

/// 시험에서 시간을 직접 움직이는 시계.
final class TestClock {
    private(set) var current = Date(timeIntervalSince1970: 1_000)
    func advance(_ seconds: Double) { current = current.addingTimeInterval(seconds) }
}

/// 취소를 무시하고 늦게 결과를 내는 변환기. 늦게 도착한 결과가 버려지는지 본다.
struct StubbornTranscriber: Transcribing {
    let text: String
    let delaySeconds: Double

    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async { onState(.ready) }

    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
        return TranscriptionOutput(text: text, seconds: delaySeconds)
    }
}

/// 영원히 준비되지 않는 모델.
struct NeverReadyTranscriber: Transcribing {
    static let fraction = 0.3

    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async {
        onState(.downloading(fraction: Self.fraction))
    }

    func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        TranscriptionOutput(text: "", seconds: 0)
    }
}
