import DictationCore
import Foundation

extension AppCoordinator {
    func stopRecordingAndTranscribe() {
        cancelMaxDurationTask()
        let id = UUID()
        transcriptionID = id
        isTailPending = true
        let tailNanoseconds = UInt64(tailSeconds * 1_000_000_000)
        transcriptionTask = Task { [weak self] in
            if tailNanoseconds > 0 { try? await Task.sleep(nanoseconds: tailNanoseconds) }
            guard !Task.isCancelled, let self, id == self.transcriptionID else { return }
            await self.stopAndTranscribe(id: id)
        }
    }

    private func stopAndTranscribe(id: UUID) async {
        isTailPending = false
        let audio = dependencies.recorder.stop()
        log.info("recording stopped seconds=\(audio.seconds)")
        guard !audio.isSilent else {
            send(.transcriptionFinished(text: ""))
            return
        }
        let settings = state.settings
        let request = TranscriptionRequest(audio: audio, language: settings.language, style: settings.style)
        do {
            let output = try await dependencies.transcriber.transcribe(request)
            finishTranscription(output, id: id)
        } catch is CancellationError {
            return
        } catch {
            failTranscription(id: id)
        }
    }

    func cancelTranscription() {
        transcriptionTask?.cancel()
        transcriptionTask = nil
        transcriptionID = UUID()
        if isTailPending {
            isTailPending = false
            dependencies.recorder.cancel()
        }
    }

    private func finishTranscription(_ output: TranscriptionOutput, id: UUID) {
        guard id == transcriptionID, !Task.isCancelled else { return }
        let text = loadReplacementTable().apply(to: output.text)
        log.info("transcribed seconds=\(output.seconds) length=\(text.count)")
        send(.transcriptionFinished(text: text))
    }

    private func failTranscription(id: UUID) {
        guard id == transcriptionID else { return }
        log.error("transcription failed")
        send(.transcriptionFailed)
    }

    func startMaxDurationTimer() {
        cancelMaxDurationTask()
        maxDurationTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Limits.maximumRecordingSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.send(.maxDurationReached)
        }
    }

    func cancelMaxDurationTask() {
        maxDurationTask?.cancel()
        maxDurationTask = nil
    }
}
