import Foundation
import AVFoundation

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published private(set) var packs: [SoundPack] = []
    @Published private(set) var isLoading = true
    @Published private(set) var previewingPackId: String?
    @Published var selectedFilter: String?

    private let packRepository: AssetPackRepository
    private let preferences: UserPreferencesRepository
    private var previewPlayer: AVAudioPlayer?
    private var previewTimer: Timer?

    init(
        packRepository: AssetPackRepository = AssetPackRepository(),
        preferences: UserPreferencesRepository = .shared
    ) {
        self.packRepository = packRepository
        self.preferences = preferences
        loadPacks()
    }

    func loadPacks() {
        isLoading = true
        packs = packRepository.getAllPacks()
        isLoading = false
    }

    func togglePreview(pack: SoundPack) {
        if previewingPackId == pack.id {
            stopPreview()
        } else {
            startPreview(pack: pack)
        }
    }

    private func startPreview(pack: SoundPack) {
        stopPreview()
        let path = pack.demoSample.isEmpty ? (pack.pads.first?.fileA ?? "") : pack.demoSample
        guard let url = AssetLocator.url(for: path) else { return }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.prepareToPlay()
            player.play()
            previewPlayer = player
            previewingPackId = pack.id

            // Auto-stop demo preview after 8 seconds
            previewTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stopPreview()
                }
            }
        } catch {
            stopPreview()
        }
    }

    func stopPreview() {
        previewTimer?.invalidate()
        previewTimer = nil
        previewPlayer?.stop()
        previewPlayer = nil
        previewingPackId = nil
    }

    func selectPack(_ packId: String) {
        stopPreview()
        preferences.lastPackId = packId
    }
}
