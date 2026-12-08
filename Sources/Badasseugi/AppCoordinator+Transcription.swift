import DictationCore
import Foundation

extension AppCoordinator {
    /// 마지막 음절이 잘리지 않게 꼬리 시간만큼 더 녹음한 뒤 멈추고 변환한다.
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
        // 녹음 데이터는 요청에만 담겨 이 작업이 끝나면 사라진다.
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
        // 꼬리 대기 중이면 녹음기가 아직 돌고 있으므로 버린다.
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

    // MARK: - 최대 녹음 시간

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
