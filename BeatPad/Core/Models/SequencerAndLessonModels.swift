import Foundation

struct LoopPattern: Equatable {
    static let stepCount = 16
    static let padCount = 12

    let packId: String
    var bpm: Int
    var swingPercent: Int
    var activeSteps: [Int: Set<Int>]

    static func empty(packId: String, bpm: Int) -> LoopPattern {
        var steps: [Int: Set<Int>] = [:]
        for pad in 0..<padCount {
            steps[pad] = []
        }
        return LoopPattern(packId: packId, bpm: bpm, swingPercent: 0, activeSteps: steps)
    }

    func isStepActive(padIndex: Int, step: Int) -> Bool {
        activeSteps[padIndex]?.contains(step) ?? false
    }

    func toggleStep(padIndex: Int, step: Int) -> LoopPattern {
        var updated = self
        var padSet = updated.activeSteps[padIndex] ?? []
        if padSet.contains(step) {
            padSet.remove(step)
        } else {
            padSet.insert(step)
        }
        updated.activeSteps[padIndex] = padSet
        return updated
    }

    func cleared() -> LoopPattern {
        var updated = self
        for pad in 0..<Self.padCount {
            updated.activeSteps[pad] = []
        }
        return updated
    }

    var hasAnyActiveSteps: Bool {
        activeSteps.values.contains { !$0.isEmpty }
    }
}

enum HitRating: String, Codable {
    case perfect = "PERFECT"
    case good = "GOOD"
    case miss = "MISS"
}

struct LessonHit: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let padIndex: Int
    let timeMs: Int64
    let durationMs: Int64

    init(id: Int, padIndex: Int, timeMs: Int64, durationMs: Int64 = 200) {
        self.id = id
        self.padIndex = padIndex
        self.timeMs = timeMs
        self.durationMs = durationMs
    }
}

struct Lesson: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let packId: String
    let title: String
    let description: String
    let bpm: Int
    let durationBars: Int
    let hits: [LessonHit]
}

struct LessonResult: Equatable {
    let lessonId: String
    let totalHits: Int
    let perfectHits: Int
    let goodHits: Int
    let missHits: Int
    let accuracyPercent: Int
    let stars: Int

    static func calculate(
        lessonId: String,
        totalHits: Int,
        perfectHits: Int,
        goodHits: Int,
        missHits: Int
    ) -> LessonResult {
        guard totalHits > 0 else {
            return LessonResult(
                lessonId: lessonId,
                totalHits: 0,
                perfectHits: 0,
                goodHits: 0,
                missHits: 0,
                accuracyPercent: 0,
                stars: 0
            )
        }
        let scorePoints = (perfectHits * 100) + (goodHits * 60)
        let maxPoints = totalHits * 100
        let accuracy = min(100, max(0, Int((Double(scorePoints) / Double(maxPoints)) * 100.0)))
        let stars: Int
        switch accuracy {
        case 85...: stars = 3
        case 65..<85: stars = 2
        case 40..<65: stars = 1
        default: stars = 0
        }
        return LessonResult(
            lessonId: lessonId,
            totalHits: totalHits,
            perfectHits: perfectHits,
            goodHits: goodHits,
            missHits: missHits,
            accuracyPercent: accuracy,
            stars: stars
        )
    }
}

struct RecordingEvent: Codable, Equatable {
    let padIndex: Int
    let pressTimeMs: Int64
    var releaseTimeMs: Int64
    let side: String
    let bpm: Int

    init(
        padIndex: Int,
        pressTimeMs: Int64,
        releaseTimeMs: Int64 = 0,
        side: String = "SIDE_A",
        bpm: Int = 140
    ) {
        self.padIndex = padIndex
        self.pressTimeMs = pressTimeMs
        self.releaseTimeMs = releaseTimeMs
        self.side = side
        self.bpm = bpm
    }
}

struct TrackItem: Codable, Identifiable, Equatable {
    let id: Int64
    var name: String
    let packId: String
    let createdAt: Int64
    let durationMs: Int64
    var filePath: String
    let eventsJson: String
}
