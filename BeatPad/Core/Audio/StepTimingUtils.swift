import Foundation

/// Pure step sequencer timing, swing math, and rhythm scoring windows.
enum StepTimingUtils {
    static let perfectWindowMs: Int64 = 60
    static let goodWindowMs: Int64 = 120

    static func calculateStepDurationMs(bpm: Int) -> Double {
        let safeBpm = min(240, max(40, bpm))
        return (60_000.0 / Double(safeBpm)) / 4.0
    }

    static func calculateStepDurationNanos(bpm: Int) -> Int64 {
        Int64(calculateStepDurationMs(bpm: bpm) * 1_000_000.0)
    }

    static func calculateSwingOffsetMs(stepIndex: Int, stepDurationMs: Double, swingPercent: Int) -> Double {
        let clampedSwing = min(50, max(0, swingPercent))
        guard stepIndex % 2 != 0 else { return 0.0 }
        return (Double(clampedSwing) / 100.0) * (stepDurationMs * 0.5)
    }

    static func calculateStepTimeMs(stepIndex: Int, bpm: Int, swingPercent: Int) -> Int64 {
        let baseStepDuration = calculateStepDurationMs(bpm: bpm)
        let regularTime = Double(stepIndex) * baseStepDuration
        let swingOffset = calculateSwingOffsetMs(
            stepIndex: stepIndex,
            stepDurationMs: baseStepDuration,
            swingPercent: swingPercent
        )
        return Int64(regularTime + swingOffset)
    }

    static func evaluateHit(tapTimeMs: Int64, targetTimeMs: Int64) -> HitRating {
        let delta = abs(tapTimeMs - targetTimeMs)
        if delta <= perfectWindowMs {
            return .perfect
        } else if delta <= goodWindowMs {
            return .good
        } else {
            return .miss
        }
    }

    static func generateEventsForBars(pattern: LoopPattern, totalBars: Int = 4) -> [RecordingEvent] {
        var events: [RecordingEvent] = []
        let stepDurationMs = calculateStepDurationMs(bpm: pattern.bpm)
        let barDurationMs = stepDurationMs * Double(LoopPattern.stepCount)

        for bar in 0..<totalBars {
            let barStartMs = Double(bar) * barDurationMs
            for step in 0..<LoopPattern.stepCount {
                let stepOffsetMs = calculateStepTimeMs(
                    stepIndex: step,
                    bpm: pattern.bpm,
                    swingPercent: pattern.swingPercent
                )
                let hitTimeMs = Int64(barStartMs + Double(stepOffsetMs))
                let releaseTimeMs = Int64(Double(hitTimeMs) + stepDurationMs)

                for padIndex in 0..<LoopPattern.padCount where pattern.isStepActive(padIndex: padIndex, step: step) {
                    events.append(
                        RecordingEvent(
                            padIndex: padIndex,
                            pressTimeMs: hitTimeMs,
                            releaseTimeMs: releaseTimeMs,
                            side: PackSide.sideA.rawValue,
                            bpm: pattern.bpm
                        )
                    )
                }
            }
        }
        return events.sorted { $0.pressTimeMs < $1.pressTimeMs }
    }
}
