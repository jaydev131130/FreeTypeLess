import Foundation

final class SampleAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private let maxSamples: Int
    private var samples: [Float] = []
    private var peak: Float = 0

    init(maxSamples: Int) {
        self.maxSamples = maxSamples
        samples.reserveCapacity(min(maxSamples, 16_000 * 30))
    }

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
