import DictationCore
import FluidAudio
import Foundation

/// 불러온 모델과 파이프라인을 한 액터 안에만 둔다 (MLModel이 격리 밖으로 나가지 않게).
actor ModelHolder {
    private var models: CoherePipeline.LoadedModels?
    private let pipeline = CoherePipeline()
    private var loading: Task<Bool, Never>?
    /// 마지막으로 시작한 변환. 다음 변환은 이것이 끝난 뒤에 시작한다.
    private var inFlight: Task<String, Error>?

    var isReady: Bool { models != nil }

    /// 여러 번 불려도 내려받기·로딩은 한 번만 한다.
    func prepare(onState: @escaping @Sendable (ModelState) -> Void) async {
        if models != nil { onState(.ready); return }
        if let loading {
            onState((await loading.value) ? .ready : .failed)
            return
        }
        let task = Task.detached(priority: .userInitiated) { [self] () -> Bool in
            await self.load(onState: onState)
        }
        loading = task
        let ok = await task.value
        loading = nil
        onState(ok ? .ready : .failed)
    }

    private func load(onState: @escaping @Sendable (ModelState) -> Void) async -> Bool {
        do {
            try ModelLocation.ensureSecureDirectory()
            onState(.downloading(fraction: 0))
            try await ModelHub.download(.cohereTranscribe2NanoCoreml, to: ModelLocation.directory) { progress in
                onState(.downloading(fraction: min(max(progress.fractionCompleted, 0), 1)))
            }
            onState(.loading)
            let dir = ModelLocation.directory.appendingPathComponent(Repo.cohereTranscribe2NanoCoreml.folderName)
            models = try await CoherePipeline.loadModels(
                encoderDir: dir, decoderDir: dir, vocabDir: dir, model: .transcribe2Nano)
            return true
        } catch {
            return false
        }
    }

    func run(audio: [Float], language: CohereAsrConfig.Language?, mode: CohereAsrConfig.TranscriptMode)
        async throws -> String
    {
        guard let models else { throw TranscriberError.notPrepared }
        let previous = inFlight
        let pipeline = self.pipeline
        // 취소돼도 Core ML이 멈추지 못할 수 있으므로, 이전 실행이 끝나기를 기다린 뒤 시작한다.
        let task = Task<String, Error> {
            _ = await previous?.result
            return try await pipeline.transcribeLong(
                audio: audio, models: models, language: language, transcriptMode: mode
            ).text
        }
        inFlight = task
        return try await task.value
    }
}
