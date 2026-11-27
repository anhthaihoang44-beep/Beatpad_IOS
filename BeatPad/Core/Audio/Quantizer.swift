import Foundation

/// Pure mathematical logic for tempo scaling, quantize boundaries, and bar timing.
enum Quantizer {
    static let minPlaybackRate: Float = 0.5
    static let maxPlaybackRate: Float = 2.0
    private static let nanosPerMinute: Int64 = 60_000_000_000

    static func calculatePlaybackRate(currentBpm: Int, packBpm: Int) -> Float {
        guard packBpm > 0 else { return 1.0 }
        let rawRate = Float(currentBpm) / Float(packBpm)
        return min(maxPlaybackRate, max(minPlaybackRate, rawRate))
    }

    static func calculateBeatDurationNanos(bpm: Int) -> Int64 {
        let safeBpm = Int64(max(1, bpm))
        return nanosPerMinute / safeBpm
    }

    static func calculateBarDurationNanos(bpm: Int, beatsPerBar: Int = 4) -> Int64 {
        calculateBeatDurationNanos(bpm: bpm) * Int64(beatsPerBar)
    }

    static func calculateDelayToNextBarNanos(
        currentNanos: Int64,
        startNanos: Int64,
        barDurationNanos: Int64
    ) -> Int64 {
        guard barDurationNanos > 0 else { return 0 }
        let elapsed = max(0, currentNanos - startNanos)
        let remainder = elapsed % barDurationNanos
        let delay = barDurationNanos - remainder
        return (delay == barDurationNanos && remainder == 0) ? 0 : delay
    }

    static func calculateDelayToNextBeatNanos(
        currentNanos: Int64,
        startNanos: Int64,
        beatDurationNanos: Int64
    ) -> Int64 {
        guard beatDurationNanos > 0 else { return 0 }
        let elapsed = max(0, currentNanos - startNanos)
        let remainder = elapsed % beatDurationNanos
        let delay = beatDurationNanos - remainder
        return (delay == beatDurationNanos && remainder == 0) ? 0 : delay
    }
}
