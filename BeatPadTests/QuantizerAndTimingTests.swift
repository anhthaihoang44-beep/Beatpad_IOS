import XCTest
@testable import BeatPad

final class QuantizerAndTimingTests: XCTestCase {
    func testPlaybackRateExactAndClamping() {
        XCTAssertEqual(Quantizer.calculatePlaybackRate(currentBpm: 140, packBpm: 140), 1.0, accuracy: 0.001)
        XCTAssertEqual(Quantizer.calculatePlaybackRate(currentBpm: 160, packBpm: 140), 1.1428, accuracy: 0.001)
        XCTAssertEqual(Quantizer.calculatePlaybackRate(currentBpm: 120, packBpm: 140), 0.8571, accuracy: 0.001)
        XCTAssertEqual(Quantizer.calculatePlaybackRate(currentBpm: 40, packBpm: 140), 0.5, accuracy: 0.001)
        XCTAssertEqual(Quantizer.calculatePlaybackRate(currentBpm: 320, packBpm: 140), 2.0, accuracy: 0.001)
    }

    func testBeatAndBarDurations() {
        XCTAssertEqual(Quantizer.calculateBeatDurationNanos(bpm: 120), 500_000_000)
        XCTAssertEqual(Quantizer.calculateBarDurationNanos(bpm: 120, beatsPerBar: 4), 2_000_000_000)
        XCTAssertEqual(Quantizer.calculateBeatDurationNanos(bpm: 60), 1_000_000_000)
    }

    func testDelayToNextBarBoundary() {
        let barNanos: Int64 = 2_000_000_000
        let startNanos: Int64 = 10_000_000_000

        XCTAssertEqual(
            Quantizer.calculateDelayToNextBarNanos(currentNanos: 10_000_000_000, startNanos: startNanos, barDurationNanos: barNanos),
            0
        )
        XCTAssertEqual(
            Quantizer.calculateDelayToNextBarNanos(currentNanos: 11_000_000_000, startNanos: startNanos, barDurationNanos: barNanos),
            1_000_000_000
        )
        XCTAssertEqual(
            Quantizer.calculateDelayToNextBarNanos(currentNanos: 11_800_000_000, startNanos: startNanos, barDurationNanos: barNanos),
            200_000_000
        )
    }

    func testStepDurationAndSwingMath() {
        XCTAssertEqual(StepTimingUtils.calculateStepDurationMs(bpm: 120), 125.0, accuracy: 0.001)
        XCTAssertEqual(StepTimingUtils.calculateStepDurationMs(bpm: 60), 250.0, accuracy: 0.001)

        let stepDuration = 125.0
        XCTAssertEqual(StepTimingUtils.calculateSwingOffsetMs(stepIndex: 0, stepDurationMs: stepDuration, swingPercent: 50), 0.0, accuracy: 0.001)
        XCTAssertEqual(StepTimingUtils.calculateSwingOffsetMs(stepIndex: 1, stepDurationMs: stepDuration, swingPercent: 50), 31.25, accuracy: 0.001)
        XCTAssertEqual(StepTimingUtils.calculateSwingOffsetMs(stepIndex: 3, stepDurationMs: stepDuration, swingPercent: 20), 12.5, accuracy: 0.001)
        XCTAssertEqual(StepTimingUtils.calculateStepTimeMs(stepIndex: 1, bpm: 120, swingPercent: 50), 156)
    }

    func testGenerateEventsForFourBars() {
        var pattern = LoopPattern.empty(packId: "test_pack", bpm: 120)
        pattern = pattern.toggleStep(padIndex: 0, step: 0)
        pattern = pattern.toggleStep(padIndex: 0, step: 4)
        pattern = pattern.toggleStep(padIndex: 0, step: 8)
        pattern = pattern.toggleStep(padIndex: 0, step: 12)

        let events = StepTimingUtils.generateEventsForBars(pattern: pattern, totalBars: 4)
        XCTAssertEqual(events.count, 16)
        XCTAssertEqual(events.first?.pressTimeMs, 0)
        XCTAssertEqual(events.last?.pressTimeMs, 7500)
    }

    func testTimingScoringAndStars() {
        XCTAssertEqual(StepTimingUtils.evaluateHit(tapTimeMs: 1000, targetTimeMs: 1000), .perfect)
        XCTAssertEqual(StepTimingUtils.evaluateHit(tapTimeMs: 1060, targetTimeMs: 1000), .perfect)
        XCTAssertEqual(StepTimingUtils.evaluateHit(tapTimeMs: 1061, targetTimeMs: 1000), .good)
        XCTAssertEqual(StepTimingUtils.evaluateHit(tapTimeMs: 1120, targetTimeMs: 1000), .good)
        XCTAssertEqual(StepTimingUtils.evaluateHit(tapTimeMs: 1121, targetTimeMs: 1000), .miss)

        let threeStars = LessonResult.calculate(lessonId: "t1", totalHits: 10, perfectHits: 9, goodHits: 1, missHits: 0)
        XCTAssertEqual(threeStars.accuracyPercent, 96)
        XCTAssertEqual(threeStars.stars, 3)

        let twoStars = LessonResult.calculate(lessonId: "t2", totalHits: 10, perfectHits: 7, goodHits: 1, missHits: 2)
        XCTAssertEqual(twoStars.accuracyPercent, 76)
        XCTAssertEqual(twoStars.stars, 2)

        let oneStar = LessonResult.calculate(lessonId: "t3", totalHits: 10, perfectHits: 3, goodHits: 2, missHits: 5)
        XCTAssertEqual(oneStar.accuracyPercent, 42)
        XCTAssertEqual(oneStar.stars, 1)

        let zeroStars = LessonResult.calculate(lessonId: "t4", totalHits: 10, perfectHits: 0, goodHits: 0, missHits: 10)
        XCTAssertEqual(zeroStars.stars, 0)
    }
}
