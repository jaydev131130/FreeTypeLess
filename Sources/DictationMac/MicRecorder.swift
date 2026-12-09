import AVFoundation
import DictationCore

public final class MicRecorder: AudioCapturing {
    private static let levelInterval: TimeInterval = 0.05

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
