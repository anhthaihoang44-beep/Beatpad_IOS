import Foundation
import Combine
import UIKit

@MainActor
final class PadViewModel: ObservableObject {
    @Published private(set) var pack: SoundPack?
    @Published private(set) var pressedPadIds: Set<Int> = []
    @Published private(set) var isLoading = true
    @Published private(set) var isRecording = false
    @Published private(set) var recordingDurationMs: Int64 = 0
    @Published var showSaveDialog = false
    @Published private(set) var recordedEventCount = 0
    @Published private(set) var defaultTrackName = ""
    @Published private(set) var isRendering = false
    @Published private(set) var renderProgress: Float = 0.0

    @Published private(set) var isPreloaded = false
    @Published private(set) var activeLoops: Set<Int> = []
    @Published private(set) var pendingLoops: Set<Int> = []
    @Published private(set) var currentBpm: Int = 140
    @Published private(set) var isMetronomeActive = false
    @Published private(set) var isQuantizeEnabled = true
    @Published private(set) var currentSide: PackSide = .sideA

    let engine: AudioEngine
    let packRepository: AssetPackRepository
    private let preferences: UserPreferencesRepository
    private let trackRepository: TrackRepository

    private var recordedEvents: [RecordingEvent] = []
    private var recordStartDate: Date?
    private var recordingTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let hapticGenerator = UIImpactFeedbackGenerator(style: .medium)

    init(
        engine: AudioEngine = .shared,
        packRepository: AssetPackRepository = AssetPackRepository(),
        preferences: UserPreferencesRepository = .shared,
        trackRepository: TrackRepository = .shared
    ) {
        self.engine = engine
        self.packRepository = packRepository
        self.preferences = preferences
        self.trackRepository = trackRepository

        bindEngine()
        hapticGenerator.prepare()
        engine.setQuantizeEnabled(preferences.quantizeDefault)
        loadPack(packId: preferences.lastPackId)
    }

    private func bindEngine() {
        engine.isPreloadedPublisher.receive(on: DispatchQueue.main).assign(to: &$isPreloaded)
        engine.activeLoopsPublisher.receive(on: DispatchQueue.main).assign(to: &$activeLoops)
        engine.pendingLoopsPublisher.receive(on: DispatchQueue.main).assign(to: &$pendingLoops)
        engine.currentBpmPublisher.receive(on: DispatchQueue.main).assign(to: &$currentBpm)
        engine.isMetronomeActivePublisher.receive(on: DispatchQueue.main).assign(to: &$isMetronomeActive)
        engine.isQuantizeEnabledPublisher.receive(on: DispatchQueue.main).assign(to: &$isQuantizeEnabled)
        engine.currentSidePublisher.receive(on: DispatchQueue.main).assign(to: &$currentSide)
    }

    func loadPack(packId: String) {
        isLoading = true
        engine.stopAll()
        let resolvedPack = packRepository.getPack(packId: packId) ?? packRepository.getPack(packId: "trap")
        guard let loaded = resolvedPack else {
            isLoading = false
            return
        }
        pack = loaded
        preferences.lastPackId = loaded.id
        Task {
            _ = await engine.preload(pack: loaded)
            isLoading = false
        }
    }

    func onPadDown(index: Int) {
        pressedPadIds.insert(index)
        engine.onPadDown(index: index)

        if preferences.hapticsEnabled {
            hapticGenerator.impactOccurred()
            hapticGenerator.prepare()
        }

        if isRecording, let start = recordStartDate {
            let pressTimeMs = Int64(Date().timeIntervalSince(start) * 1000.0)
            let event = RecordingEvent(
                padIndex: index,
                pressTimeMs: pressTimeMs,
                side: currentSide.rawValue,
                bpm: currentBpm
            )
            recordedEvents.append(event)
            recordedEventCount = recordedEvents.count
        }
    }

    func onPadUp(index: Int) {
        pressedPadIds.remove(index)
        engine.onPadUp(index: index)

        if isRecording, let start = recordStartDate,
           let lastIdx = recordedEvents.lastIndex(where: { $0.padIndex == index && $0.releaseTimeMs == 0 }) {
            let releaseMs = Int64(Date().timeIntervalSince(start) * 1000.0)
            recordedEvents[lastIdx].releaseTimeMs = releaseMs
        }
    }

    func toggleRecord() {
        if !isRecording {
            recordedEvents.removeAll()
            recordStartDate = Date()
            isRecording = true
            recordingDurationMs = 0
            recordedEventCount = 0
            showSaveDialog = false

            recordingTimer?.invalidate()
            recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, let start = self.recordStartDate else { return }
                    self.recordingDurationMs = Int64(Date().timeIntervalSince(start) * 1000.0)
                }
            }
        } else {
            recordingTimer?.invalidate()
            recordingTimer = nil
            let duration = recordStartDate.map { Int64(Date().timeIntervalSince($0) * 1000.0) } ?? 0
            isRecording = false
            recordingDurationMs = duration

            if recordedEvents.isEmpty {
                recordingDurationMs = 0
                showSaveDialog = false
            } else {
                let packName = pack?.name ?? "Beat"
                let suffix = Int(Date().timeIntervalSince1970 * 1000) % 1000
                defaultTrackName = "\(packName) Track \(suffix)"
                showSaveDialog = true
            }
        }
    }

    func saveTrack(named trackName: String) {
        guard let pack else { return }
        let eventsToMix = recordedEvents
        let duration = recordingDurationMs
        let finalName = trackName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? defaultTrackName
            : trackName.trimmingCharacters(in: .whitespacesAndNewlines)

        showSaveDialog = false
        isRendering = true
        renderProgress = 0.05

        Task {
            let wavURL = trackRepository.recordingsDirectory
                .appendingPathComponent("track_\(UUID().uuidString).wav")
            let result = await AudioRenderer.renderMixToWav(
                pack: pack,
                events: eventsToMix,
                destinationURL: wavURL,
                recordingDurationMs: duration,
                onProgress: { progress in
                    Task { @MainActor [weak self] in
                        self?.renderProgress = progress
                    }
                }
            )

            if case .success(let outputURL) = result {
                let eventsJson = (try? String(data: JSONEncoder().encode(eventsToMix), encoding: .utf8)) ?? "[]"
                trackRepository.insertTrack(
                    name: finalName,
                    packId: pack.id,
                    durationMs: duration,
                    fileURL: outputURL,
                    eventsJson: eventsJson
                )
            }

            recordedEvents.removeAll()
            isRendering = false
            renderProgress = 0.0
            recordingDurationMs = 0
            recordedEventCount = 0
        }
    }

    func discardRecording() {
        recordedEvents.removeAll()
        showSaveDialog = false
        isRecording = false
        recordingDurationMs = 0
        recordedEventCount = 0
    }

    func toggleSide() { engine.toggleSide() }
    func setBpm(_ newBpm: Int) { engine.setBpm(newBpm) }
    func toggleMetronome() { engine.toggleMetronome() }
    func setQuantizeEnabled(_ enabled: Bool) { engine.setQuantizeEnabled(enabled) }
    func stopAll() { engine.stopAll() }
    func pauseAudio() { engine.pauseAll() }
    func resumeAudio() { engine.resumeAll() }
}
