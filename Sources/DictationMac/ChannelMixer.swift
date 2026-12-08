import AVFoundation

/// 여러 채널을 평균 내어 모노로 만든다.
enum ChannelMixer {
    static func mono(_ pcm: AVAudioPCMBuffer) -> [Float] {
        guard let data = pcm.floatChannelData else { return [] }
        let frames = Int(pcm.frameLength)
        let channels = Int(pcm.format.channelCount)
        guard channels > 1 else { return Array(UnsafeBufferPointer(start: data[0], count: frames)) }
        var mixed = [Float](repeating: 0, count: frames)
        for channel in 0..<channels {
            let source = data[channel]
            for frame in 0..<frames { mixed[frame] += source[frame] }
        }
        let scale = 1 / Float(channels)
        return mixed.map { $0 * scale }
    }
}
