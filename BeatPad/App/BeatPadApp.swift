import SwiftUI
import AVFoundation

@main
struct BeatPadApp: App {
    @StateObject private var padViewModel = PadViewModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Self.configureAudioSession()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView(padViewModel: padViewModel)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { newPhase in
            switch newPhase {
            case .background:
                padViewModel.pauseAudio()
            case .active:
                padViewModel.resumeAudio()
            default:
                break
            }
        }
    }

    private static func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
        } catch {
            print("Failed to configure audio session: \(error.localizedDescription)")
        }
    }
}
