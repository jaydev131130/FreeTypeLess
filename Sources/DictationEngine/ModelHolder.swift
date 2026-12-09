import DictationCore
import FluidAudio
import Foundation

actor ModelHolder {
    private var models: CoherePipeline.LoadedModels?
    private let pipeline = CoherePipeline()
    private var loading: Task<Bool, Never>?
    private var inFlight: Task<String, Error>?

    var isReady: Bool { models != nil }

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
            let dir = ModelLocation.directory.appendingPathComponent(Repo.cohereTranscribe2NanoCoreml.folderName)
            if !ModelManifest.isIntact(in: dir) {
                try await download(onState: onState)
                ModelManifest.removeUnlistedFiles(in: dir)
                guard ModelManifest.isIntact(in: dir) else {
                    try? FileManager.default.removeItem(at: dir)
                    return false
                }
            }
            onState(.loading)
            models = try await CoherePipeline.loadModels(
                encoderDir: dir, decoderDir: dir, vocabDir: dir, model: .transcribe2Nano)
            return true
        } catch {
            return false
        }
    }

    private func download(onState: @escaping @Sendable (ModelState) -> Void) async throws {
        ModelRegistry.revisionOverrides = [ModelManifest.repository: ModelManifest.revision]
        onState(.downloading(fraction: 0))
        try await ModelHub.download(.cohereTranscribe2NanoCoreml, to: ModelLocation.directory) { progress in
            onState(.downloading(fraction: min(max(progress.fractionCompleted, 0), 1)))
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
