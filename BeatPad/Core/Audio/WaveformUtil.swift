import Foundation

enum WaveformUtil {
    /// Downsamples 16-bit PCM samples into `barCount` normalized RMS amplitudes in `[0.08, 1.0]`.
    static func downsamplePCM(_ samples: [Int16], barCount: Int = 40) -> [Float] {
        let safeCount = max(1, barCount)
        guard !samples.isEmpty else {
            return Array(repeating: 0.1, count: safeCount)
        }

        var bars = [Float](repeating: 0.0, count: safeCount)
        let chunkSize = Double(samples.count) / Double(safeCount)
        var globalMax: Float = 0.0

        for i in 0..<safeCount {
            let start = min(samples.count - 1, max(0, Int(Double(i) * chunkSize)))
            let end = min(samples.count, max(start + 1, Int(Double(i + 1) * chunkSize)))

            var sumSquares = 0.0
            var count = 0
            for j in start..<end {
                let norm = Double(samples[j]) / 32768.0
                sumSquares += norm * norm
                count += 1
            }

            let rms = count > 0 ? Float(sqrt(sumSquares / Double(count))) : 0.0
            bars[i] = rms
            if rms > globalMax { globalMax = rms }
        }

        let scale: Float = globalMax > 0.001 ? (0.95 / globalMax) : 1.0
        return bars.map { min(1.0, max(0.08, $0 * scale)) }
    }

    /// Reads 16-bit PCM from a WAV file and downsamples to `barCount` bars.
    static func downsampleFromWavFile(url: URL, barCount: Int = 40) -> [Float] {
        let safeCount = max(1, barCount)
        guard let data = try? Data(contentsOf: url), data.count > 44 else {
            return Array(repeating: 0.1, count: safeCount)
        }

        let payload = data.subdata(in: 44..<data.count)
        let sampleCount = payload.count / 2
        var samples = [Int16](repeating: 0, count: sampleCount)
        for i in 0..<sampleCount {
            samples[i] = payload.readInt16LE(at: i * 2)
        }
        return downsamplePCM(samples, barCount: safeCount)
    }
}
