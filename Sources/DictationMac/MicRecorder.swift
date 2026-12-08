import AVFoundation
import DictationCore

/// AVAudioEngine으로 마이크를 받는다. 오디오는 메모리에만 두고 파일로 저장하지 않는다.
public final class MicRecorder: AudioCapturing {
    private static let levelInterval: TimeInterval = 0.05  // 20Hz

    public var onLevel: (@MainActor @Sendable (Float) -> Void)?
    public var onFailure: (@MainActor @Sendable (RecorderError) -> Void)?

    private var engine: AVAudioEngine?
    private var accumulator: SampleAccumulator?
    private var sampleRate: Double = RecordedAudio.sampleRate
    private var configObserver: NSObjectProtocol?

    public init() {}

    public func start() throws {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            throw RecorderError.permissionDenied
        }
        discard()
        // 녹음마다 새 엔진을 만든다. 쉬는 동안 장치가 바뀌어도 낡은 포맷이 남지 않는다.
        let engine = AVAudioEngine()
        let format = engine.inputNode.inputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else { throw RecorderError.noInputDevice }
        let buffer = SampleAccumulator(maxSamples: Int(Limits.maximumRecordingSeconds * format.sampleRate))
        engine.inputNode.installTap(
            onBus: 0, bufferSize: 4_096, format: format,
            block: Self.makeTap(buffer: buffer, interval: Self.levelInterval, sink: levelSink()))
        do {
            try engine.start()
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            Log.error("오디오 엔진 시작 실패")
            throw RecorderError.engineFailed
        }
        self.engine = engine
        accumulator = buffer
        sampleRate = format.sampleRate
        observeConfigurationChange(of: engine)
        Log.info("녹음 시작 (\(Int(format.sampleRate))Hz)")
    }

    public func stop() -> RecordedAudio {
        guard let buffer = accumulator else { return RecordedAudio(samples: [], peakLevel: 0) }
        discard()
        let captured = buffer.snapshot()
        let samples = Resampler.toRecognitionRate(captured.samples, from: sampleRate)
        Log.info("녹음 종료 (샘플 \(samples.count)개)")
        return RecordedAudio(samples: samples, peakLevel: captured.peak)
    }

    public func cancel() {
        discard()
        Log.info("녹음 취소")
    }

    private func discard() {
        removeConfigurationObserver()
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        accumulator = nil
    }

    private func levelSink() -> @Sendable (Float) -> Void {
        { [weak self] level in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, self.accumulator != nil else { return }
                    self.onLevel?(level)
                }
            }
        }
    }

    /// 격리 없는 static 함수에서 만들어 오디오 스레드에서 안전하게 불리게 한다.
    private nonisolated static func makeTap(
        buffer: SampleAccumulator, interval: TimeInterval, sink: @escaping @Sendable (Float) -> Void
    ) -> AVAudioNodeTapBlock {
        let gate = LevelGate(interval: interval)
        return { pcm, _ in
            guard pcm.frameLength > 0 else { return }
            let mono = ChannelMixer.mono(pcm)
            let level = mono.withUnsafeBufferPointer { buffer.append($0.baseAddress!, count: $0.count) }
            if gate.shouldFire() { sink(min(level, 1)) }
        }
    }

    /// 장치 설정이 바뀌어도(예: AirPods 프로필 전환) 지금까지 받은 소리는 유지한다.
    /// 엔진이 멈췄고 받은 소리도 없을 때만 실패로 알린다.
    private func observeConfigurationChange(of engine: AVAudioEngine) {
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let buffer = self.accumulator else { return }
                Log.info("녹음 중 오디오 장치 설정이 바뀜")
                guard !engine.isRunning, buffer.isEmpty else { return }
                self.discard()
                self.onFailure?(.engineFailed)
            }
        }
    }

    private func removeConfigurationObserver() {
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
        configObserver = nil
    }
}

/// 오디오 스레드에서 호출 빈도를 제한한다.
private final class LevelGate: @unchecked Sendable {
    private let interval: TimeInterval
    private var last: TimeInterval = 0

    init(interval: TimeInterval) { self.interval = interval }

    func shouldFire() -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - last >= interval else { return false }
        last = now
        return true
    }
}
