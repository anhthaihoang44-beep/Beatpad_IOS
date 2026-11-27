import Foundation

@MainActor
final class LoopEditorViewModel: ObservableObject {
    @Published private(set) var pack: SoundPack
    @Published private(set) var pattern: LoopPattern
    @Published private(set) var isPlaying = false
    @Published private(set) var currentStep = 0
    @Published private(set) var isMetronomeActive = false
    @Published private(set) var isRendering = false
    @Published private(set) var renderProgress: Float = 0.0
    @Published var saveMessage: String?

    private let audioEngine: AudioEngine
    private let trackRepository: TrackRepository
    private var playbackTask: Task<Void, Never>?

    init(
        pack: SoundPack,
        audioEngine: AudioEngine = .shared,
        trackRepository: TrackRepository = .shared
    ) {
        self.pack = pack
        self.pattern = LoopPattern.empty(packId: pack.id, bpm: pack.bpm)
        self.audioEngine = audioEngine
        self.trackRepository = trackRepository
    }

    func toggleStep(padIndex: Int, step: Int) {
        pattern = pattern.toggleStep(padIndex: padIndex, step: step)
    }

    func clearPattern() {
        pattern = pattern.cleared()
    }

    func setBpm(_ newBpm: Int) {
        let clamped = min(240, max(40, newBpm))
        pattern.bpm = clamped
        audioEngine.setBpm(clamped)
    }

    func setSwing(_ swingPercent: Int) {
        pattern.swingPercent = min(50, max(0, swingPercent))
    }

    func toggleMetronome() {
        isMetronomeActive.toggle()
    }

    func togglePlay() {
        if isPlaying {
            stopPlayback()
        } else {
            startPlayback()
        }
    }

    func stopPlayback() {
        playbackTask?.cancel()
        playbackTask = nil
        isPlaying = false
        currentStep = 0
    }

    private func startPlayback() {
        playbackTask?.cancel()
        isPlaying = true
        currentStep = 0

        playbackTask = Task { [weak self] in
            var step = 0
            while !Task.isCancelled {
                guard let self, self.isPlaying else { break }
                self.currentStep = step
                let currentPattern = self.pattern

                if self.isMetronomeActive && step % 4 == 0 {
                    self.audioEngine.playMetronomeTick(isAccent: step == 0)
                }

                for padIndex in 0..<LoopPattern.padCount where currentPattern.isStepActive(padIndex: padIndex, step: step) {
                    self.audioEngine.onPadDown(index: padIndex)
                }

                let baseDurationMs = StepTimingUtils.calculateStepDurationMs(bpm: currentPattern.bpm)
                let swingOffsetMs = StepTimingUtils.calculateSwingOffsetMs(
                    stepIndex: step,
                    stepDurationMs: baseDurationMs,
                    swingPercent: currentPattern.swingPercent
                )
                let delayMs = max(10.0, baseDurationMs + swingOffsetMs)
                try? await Task.sleep(nanoseconds: UInt64(delayMs * 1_000_000))
                step = (step + 1) % LoopPattern.stepCount
            }
        }
    }

    func saveAsTrack() {
        guard pattern.hasAnyActiveSteps else {
            saveMessage = "Grid is empty. Add some beats first!"
            return
        }

        stopPlayback()
        isRendering = true
        renderProgress = 0.05

        let patternSnapshot = pattern
        let packSnapshot = pack

        Task {
            let events = StepTimingUtils.generateEventsForBars(pattern: patternSnapshot, totalBars: 4)
            let stepDurationMs = StepTimingUtils.calculateStepDurationMs(bpm: patternSnapshot.bpm)
            let durationMs = Int64(stepDurationMs * Double(LoopPattern.stepCount) * 4.0)
            let wavURL = trackRepository.recordingsDirectory
                .appendingPathComponent("loop_\(UUID().uuidString).wav")

            let result = await AudioRenderer.renderMixToWav(
                pack: packSnapshot,
                events: events,
                destinationURL: wavURL,
                recordingDurationMs: durationMs,
                onProgress: { progress in
                    Task { @MainActor [weak self] in
                        self?.renderProgress = progress
                    }
                }
            )

            isRendering = false
            switch result {
            case .success(let fileURL):
                let eventsJson = (try? String(data: JSONEncoder().encode(events), encoding: .utf8)) ?? "[]"
                trackRepository.insertTrack(
                    name: "\(packSnapshot.name) 4-Bar Loop",
                    packId: packSnapshot.id,
                    durationMs: durationMs,
                    fileURL: fileURL,
                    eventsJson: eventsJson
                )
                saveMessage = "Saved 4 bars to My Tracks!"
            case .failure:
                saveMessage = "Failed to render WAV audio."
            }
        }
    }
}
