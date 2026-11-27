import Foundation
import AVFoundation
import Combine

@MainActor
final class TracksViewModel: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var tracks: [TrackItem] = []
    @Published private(set) var playingTrackId: Int64?
    @Published private(set) var playbackProgress: Float = 0.0
    @Published private(set) var waveforms: [Int64: [Float]] = [:]

    private let trackRepository: TrackRepository
    private var player: AVAudioPlayer?
    private var progressTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(trackRepository: TrackRepository = .shared) {
        self.trackRepository = trackRepository
        super.init()
        trackRepository.$tracks
            .receive(on: DispatchQueue.main)
            .sink { [weak self] items in
                self?.tracks = items
            }
            .store(in: &cancellables)
    }

    func refresh() {
        trackRepository.loadTracks()
    }

    func loadWaveform(for track: TrackItem) {
        guard waveforms[track.id] == nil else { return }
        let fileURL = trackRepository.resolvedFileURL(for: track)
        Task.detached(priority: .utility) { [weak self] in
            let bars = WaveformUtil.downsampleFromWavFile(url: fileURL, barCount: 40)
            await MainActor.run {
                self?.waveforms[track.id] = bars
            }
        }
    }

    func togglePlay(_ track: TrackItem) {
        if playingTrackId == track.id {
            stopPlayback()
        } else {
            startPlayback(track)
        }
    }

    private func startPlayback(_ track: TrackItem) {
        stopPlayback()
        let url = trackRepository.resolvedFileURL(for: track)
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        do {
            let audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer.delegate = self
            audioPlayer.prepareToPlay()
            audioPlayer.play()
            player = audioPlayer
            playingTrackId = track.id
            playbackProgress = 0.0

            progressTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, let activePlayer = self.player, activePlayer.isPlaying else { return }
                    let total = max(0.01, activePlayer.duration)
                    self.playbackProgress = Float(min(1.0, max(0.0, activePlayer.currentTime / total)))
                }
            }
        } catch {
            stopPlayback()
        }
    }

    func stopPlayback() {
        progressTimer?.invalidate()
        progressTimer = nil
        player?.stop()
        player = nil
        playingTrackId = nil
        playbackProgress = 0.0
    }

    func renameTrack(id: Int64, newName: String) {
        trackRepository.renameTrack(id: id, newName: newName)
    }

    func deleteTrack(_ track: TrackItem) {
        if playingTrackId == track.id {
            stopPlayback()
        }
        waveforms.removeValue(forKey: track.id)
        trackRepository.deleteTrack(track)
    }

    func shareURL(for track: TrackItem) -> URL? {
        let url = trackRepository.resolvedFileURL(for: track)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.stopPlayback()
        }
    }
}
