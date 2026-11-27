import Foundation

enum LessonTab: String {
    case listen = "LISTEN"
    case play = "PLAY"
}

@MainActor
final class LessonArenaViewModel: ObservableObject {
    let lesson: Lesson
    @Published private(set) var pack: SoundPack?
    @Published private(set) var activeTab: LessonTab = .listen
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTimeMs: Int64 = 0
    @Published private(set) var totalDurationMs: Int64
    @Published private(set) var activeLitPads: Set<Int> = []
    @Published private(set) var usedPadIndices: Set<Int>
    @Published private(set) var nextTargetHit: LessonHit?
    @Published private(set) var upcomingHitsPerPad: [Int: Int] = [:]
    @Published private(set) var lastRating: HitRating?
    @Published private(set) var perfectHits = 0
    @Published private(set) var goodHits = 0
    @Published private(set) var missHits = 0
    @Published private(set) var runningAccuracy = 100
    @Published private(set) var completedResult: LessonResult?

    private let audioEngine: AudioEngine
    private let packRepository: AssetPackRepository
    private let lessonRepository: AssetLessonRepository
    private let preferences: UserPreferencesRepository

    private var playbackTask: Task<Void, Never>?
    private var hitJudgedMap: [Int: HitRating] = [:]
    private var sessionStartDate = Date()

    init(
        lesson: Lesson,
        audioEngine: AudioEngine = .shared,
        packRepository: AssetPackRepository = AssetPackRepository(),
        lessonRepository: AssetLessonRepository = AssetLessonRepository(),
        preferences: UserPreferencesRepository = .shared
    ) {
        self.lesson = lesson
        self.audioEngine = audioEngine
        self.packRepository = packRepository
        self.lessonRepository = lessonRepository
        self.preferences = preferences

        let maxHit = lesson.hits.map { $0.timeMs + $0.durationMs }.max() ?? 2000
        let barMs = Int64((240_000.0 / Double(max(1, lesson.bpm))) * Double(lesson.durationBars))
        self.totalDurationMs = max(maxHit, barMs)
        self.usedPadIndices = Set(lesson.hits.map { $0.padIndex })

        loadPackAndStart()
    }

    private func loadPackAndStart() {
        let normalizedPackId = lesson.packId == "neon_trap" ? "trap" : lesson.packId
        let loaded = packRepository.getPack(packId: normalizedPackId)
            ?? packRepository.getPack(packId: lesson.packId)
            ?? packRepository.getPack(packId: "trap")
        pack = loaded
        Task {
            if let loaded {
                _ = await audioEngine.preload(pack: loaded)
            }
            switchTab(.listen)
        }
    }

    func switchTab(_ tab: LessonTab) {
        stopSession()
        activeTab = tab
        currentTimeMs = 0
        activeLitPads = []
        nextTargetHit = nil
        upcomingHitsPerPad = [:]
        lastRating = nil
        perfectHits = 0
        goodHits = 0
        missHits = 0
        runningAccuracy = 100
        completedResult = nil
        hitJudgedMap.removeAll()
        startSession()
    }

    func retry() {
        switchTab(activeTab)
    }

    func togglePlayPause() {
        if isPlaying {
            stopSession()
        } else {
            startSession()
        }
    }

    func stopSession() {
        playbackTask?.cancel()
        playbackTask = nil
        isPlaying = false
        activeLitPads = []
        nextTargetHit = nil
    }

    private func startSession() {
        playbackTask?.cancel()
        hitJudgedMap.removeAll()
        sessionStartDate = Date()
        isPlaying = true
        currentTimeMs = 0
        completedResult = nil
        perfectHits = 0
        goodHits = 0
        missHits = 0
        runningAccuracy = 100

        playbackTask = Task { [weak self] in
            var playedHits: Set<Int> = []
            while !Task.isCancelled {
                guard let self, self.isPlaying else { break }
                let elapsed = Int64(Date().timeIntervalSince(self.sessionStartDate) * 1000.0)
                self.currentTimeMs = elapsed

                if self.activeTab == .listen {
                    var lit: Set<Int> = []
                    for hit in self.lesson.hits {
                        if elapsed >= hit.timeMs && elapsed < (hit.timeMs + hit.durationMs) {
                            lit.insert(hit.padIndex)
                        }
                        if elapsed >= hit.timeMs && !playedHits.contains(hit.id) {
                            playedHits.insert(hit.id)
                            self.audioEngine.onPadDown(index: hit.padIndex)
                        }
                    }
                    self.activeLitPads = lit
                } else {
                    let upcoming = self.lesson.hits.filter { hit in
                        self.hitJudgedMap[hit.id] == nil && hit.timeMs >= elapsed - StepTimingUtils.goodWindowMs
                    }
                    self.nextTargetHit = upcoming.min(by: { $0.timeMs < $1.timeMs })
                    var counts: [Int: Int] = [:]
                    for hit in upcoming {
                        counts[hit.padIndex, default: 0] += 1
                    }
                    self.upcomingHitsPerPad = counts

                    for hit in self.lesson.hits where self.hitJudgedMap[hit.id] == nil && elapsed > hit.timeMs + StepTimingUtils.goodWindowMs {
                        self.recordRating(hitId: hit.id, rating: .miss)
                    }
                }

                if elapsed >= self.totalDurationMs + 300 {
                    if self.activeTab == .listen {
                        self.sessionStartDate = Date()
                        playedHits.removeAll()
                    } else {
                        self.finishPlaySession()
                        break
                    }
                }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
    }

    func onPadDown(padIndex: Int) {
        audioEngine.onPadDown(index: padIndex)
        guard activeTab == .play, isPlaying else { return }

        let adjustedElapsed = currentTimeMs - Int64(preferences.latencyOffsetMs)
        let candidate = lesson.hits
            .filter { $0.padIndex == padIndex && hitJudgedMap[$0.id] == nil && abs(adjustedElapsed - $0.timeMs) <= 250 }
            .min { abs(adjustedElapsed - $0.timeMs) < abs(adjustedElapsed - $1.timeMs) }

        if let candidate {
            let rating = StepTimingUtils.evaluateHit(tapTimeMs: adjustedElapsed, targetTimeMs: candidate.timeMs)
            recordRating(hitId: candidate.id, rating: rating)
        } else {
            recordRating(hitId: -1, rating: .miss)
        }

        activeLitPads.insert(padIndex)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.activeLitPads.remove(padIndex)
        }
    }

    func onPadUp(padIndex: Int) {
        audioEngine.onPadUp(index: padIndex)
    }

    private func recordRating(hitId: Int, rating: HitRating) {
        if hitId >= 0 {
            hitJudgedMap[hitId] = rating
        }
        switch rating {
        case .perfect: perfectHits += 1
        case .good: goodHits += 1
        case .miss: missHits += 1
        }
        let total = perfectHits + goodHits + missHits
        if total > 0 {
            let score = (perfectHits * 100) + (goodHits * 60)
            runningAccuracy = min(100, max(0, Int((Double(score) / Double(total * 100)) * 100.0)))
        }
        lastRating = rating
    }

    private func finishPlaySession() {
        stopSession()
        for hit in lesson.hits where hitJudgedMap[hit.id] == nil {
            recordRating(hitId: hit.id, rating: .miss)
        }

        let total = lesson.hits.count
        let miss = max(0, total - perfectHits - goodHits)
        let result = LessonResult.calculate(
            lessonId: lesson.id,
            totalHits: total,
            perfectHits: perfectHits,
            goodHits: goodHits,
            missHits: miss
        )
        completedResult = result
        lessonRepository.saveLessonStars(lessonId: lesson.id, stars: result.stars)
    }
}
