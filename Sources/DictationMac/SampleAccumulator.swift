import Foundation

/// 녹음 스레드에서 모은 샘플과 입력 크기를 잠금으로 보호한다.
final class SampleAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private let maxSamples: Int
    private var samples: [Float] = []
    private var peak: Float = 0

    init(maxSamples: Int) {
        self.maxSamples = maxSamples
        samples.reserveCapacity(min(maxSamples, 16_000 * 30))
    }

    /// 이번 조각의 최대 크기(0...1)를 돌려준다. 상한을 넘는 샘플은 버린다.
    func append(_ pointer: UnsafePointer<Float>, count: Int) -> Float {
        var chunkPeak: Float = 0
        for index in 0..<count { chunkPeak = max(chunkPeak, abs(pointer[index])) }
        lock.lock()
        defer { lock.unlock() }
        peak = max(peak, chunkPeak)
        let room = max(0, maxSamples - samples.count)
        samples.append(contentsOf: UnsafeBufferPointer(start: pointer, count: min(count, room)))
        return chunkPeak
    }

    var isEmpty: Bool {
        lock.lock()
        defer { lock.unlock() }
        return samples.isEmpty
    }

    func snapshot() -> (samples: [Float], peak: Float) {
        lock.lock()
        defer { lock.unlock() }
        return (samples, peak)
    }
}
