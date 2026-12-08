import AVFoundation
import DictationCore
import FluidAudio

/// 하드웨어 샘플레이트의 모노 샘플을 16kHz로 바꾼다.
enum Resampler {
    static func toRecognitionRate(_ samples: [Float], from rate: Double) -> [Float] {
        guard rate != RecordedAudio.sampleRate else { return samples }
        if let converted = try? AudioConverter().resample(samples, from: rate) { return converted }
        Log.error("FluidAudio 리샘플 실패, AVAudioConverter로 대체")
        return fallback(samples, from: rate) ?? []
    }

    private static func fallback(_ samples: [Float], from rate: Double) -> [Float]? {
        guard
            let input = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
            let output = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: RecordedAudio.sampleRate, channels: 1, interleaved: false),
            let converter = AVAudioConverter(from: input, to: output),
            let source = AVAudioPCMBuffer(pcmFormat: input, frameCapacity: AVAudioFrameCount(samples.count))
        else { return nil }
        source.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source.floatChannelData?[0].update(from: $0.baseAddress!, count: samples.count) }
        let capacity = AVAudioFrameCount(Double(samples.count) * RecordedAudio.sampleRate / rate) + 1_024
        guard let target = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return nil }
        var supplied = false
        var error: NSError?
        converter.convert(to: target, error: &error) { _, status in
            if supplied { status.pointee = .endOfStream; return nil }
            supplied = true
            status.pointee = .haveData
            return source
        }
        guard error == nil, let data = target.floatChannelData else { return nil }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(target.frameLength)))
    }
}
