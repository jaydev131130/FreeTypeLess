import DictationCore
import FluidAudio
import Foundation

public enum TranscriberError: Error, Sendable, Equatable {
    case notPrepared
}

/// Cohere Transcribe 2.0 Nano로 받아쓰기. 모델은 내부 액터가 가진다.
public final class NanoTranscriber: Transcribing {
    private let holder = ModelHolder()

    public init() {}

    public func prepare(onState: @escaping @Sendable (ModelState) -> Void) async {
        await holder.prepare(onState: onState)
    }

    public func transcribe(_ request: TranscriptionRequest) async throws -> TranscriptionOutput {
        try Task.checkCancellation()
        let started = Date()
        let text = try await holder.run(
            audio: request.audio.samples,
            language: Self.language(request.language),
            mode: Self.mode(request.style))
        try Task.checkCancellation()
        return TranscriptionOutput(text: text, seconds: Date().timeIntervalSince(started))
    }

    private static func language(_ language: DictationLanguage) -> CohereAsrConfig.Language? {
        switch language {
        case .korean: return .korean
        case .english: return .english
        case .auto: return nil
        }
    }

    private static func mode(_ style: DictationStyle) -> CohereAsrConfig.TranscriptMode {
        style == .clean ? .clean : .verbatim
    }
}
