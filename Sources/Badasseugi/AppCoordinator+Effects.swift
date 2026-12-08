import DictationCore

extension AppCoordinator {
    /// 효과 하나를 실행한다.
    func perform(_ effect: DictationEffect) {
        let deps = dependencies
        switch effect {
        case .startRecording: startRecording()
        case .stopRecordingAndTranscribe: stopRecordingAndTranscribe()
        case .cancelRecording: deps.recorder.cancel()
        case .cancelTranscription: cancelTranscription()
        case let .insert(request): insert(request)
        case let .showHUD(content, hideAfter): hud.show(content, hideAfter: hideAfter)
        case let .play(cue): deps.sounds.play(cue)
        case let .captureEscape(captured): deps.hotkeys.setEscapeCaptured(captured)
        case .requestMicrophone: requestMicrophone()
        case let .openSettings(pane): deps.permissions.openSettings(pane)
        case let .registerHotkey(preset): setHotkeyRegistration(deps.hotkeys.register(preset))
        case let .saveSettings(settings): deps.settingsStore.save(settings)
        }
    }

    private func startRecording() {
        do {
            try dependencies.recorder.start()
            startMaxDurationTimer()
            log.info("recording started")
        } catch let error as RecorderError {
            log.error("recorder start failed")
            send(.recorderFailed(error))
        } catch {
            log.error("recorder start failed with unknown error")
            send(.recorderFailed(.engineFailed))
        }
    }

    private func insert(_ request: InsertionRequest) {
        log.info("inserting length=\(request.text.count)")
        Task { [weak self] in
            guard let self else { return }
            let outcome = await self.dependencies.inserter.insert(request)
            self.send(.inserted(outcome))
        }
    }

    private func requestMicrophone() {
        Task { [weak self] in
            _ = await self?.dependencies.permissions.requestMicrophone()
        }
    }
}
