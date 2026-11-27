import SwiftUI
import UIKit

struct TracksView: View {
    @ObservedObject var viewModel: TracksViewModel
    @ObservedObject var preferences: UserPreferencesRepository

    @State private var trackToRename: TrackItem?
    @State private var renameDraft = ""
    @State private var trackToDelete: TrackItem?
    @State private var shareURLItem: ShareableURL?

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                headerBar

                if viewModel.tracks.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.tracks) { track in
                                let isPlaying = viewModel.playingTrackId == track.id
                                let bars = viewModel.waveforms[track.id] ?? Array(repeating: Float(0.15), count: 40)
                                TrackCardView(
                                    track: track,
                                    isPlaying: isPlaying,
                                    progress: isPlaying ? viewModel.playbackProgress : 0.0,
                                    waveformBars: bars,
                                    onPlayToggle: { viewModel.togglePlay(track) },
                                    onRenameClick: {
                                        renameDraft = track.name
                                        trackToRename = track
                                    },
                                    onDeleteClick: { trackToDelete = track },
                                    onShareClick: {
                                        if let url = viewModel.shareURL(for: track) {
                                            shareURLItem = ShareableURL(url: url)
                                        }
                                    }
                                )
                                .onAppear {
                                    viewModel.loadWaveform(for: track)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
        }
        .onAppear {
            viewModel.refresh()
        }
        .onDisappear {
            viewModel.stopPlayback()
        }
        .alert(L10n.string("rename_track", language: preferences.appLanguage), isPresented: Binding(
            get: { trackToRename != nil },
            set: { if !$0 { trackToRename = nil } }
        )) {
            TextField("Track Name", text: $renameDraft)
            Button(L10n.string("save", language: preferences.appLanguage)) {
                if let track = trackToRename {
                    viewModel.renameTrack(id: track.id, newName: renameDraft)
                }
                trackToRename = nil
            }
            Button(L10n.string("cancel", language: preferences.appLanguage), role: .cancel) {
                trackToRename = nil
            }
        }
        .alert(L10n.string("delete_track", language: preferences.appLanguage), isPresented: Binding(
            get: { trackToDelete != nil },
            set: { if !$0 { trackToDelete = nil } }
        )) {
            Button(L10n.string("delete", language: preferences.appLanguage), role: .destructive) {
                if let track = trackToDelete {
                    viewModel.deleteTrack(track)
                }
                trackToDelete = nil
            }
            Button(L10n.string("cancel", language: preferences.appLanguage), role: .cancel) {
                trackToDelete = nil
            }
        } message: {
            Text(L10n.string("delete_confirm", language: preferences.appLanguage))
        }
        .sheet(item: $shareURLItem) { item in
            ActivityShareSheet(activityItems: [item.url])
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "music.note")
                .font(.system(size: 22))
                .foregroundColor(AppTheme.amberAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.string("tracks_title", language: preferences.appLanguage))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(AppTheme.textPrimary)
                Text(viewModel.tracks.isEmpty ? "No saved recordings" : "\(viewModel.tracks.count) recordings")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.textSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            ZStack {
                Circle()
                    .fill(AppTheme.surfaceDark)
                    .frame(width: 72, height: 72)
                Circle()
                    .fill(AppTheme.padRecordingRed.opacity(0.85))
                    .frame(width: 30, height: 30)
            }
            Text("No Recordings Yet")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)
            Text(L10n.string("no_tracks_message", language: preferences.appLanguage))
                .font(.system(size: 13))
                .foregroundColor(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ShareableURL: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct TrackCardView: View {
    let track: TrackItem
    let isPlaying: Bool
    let progress: Float
    let waveformBars: [Float]
    let onPlayToggle: () -> Void
    let onRenameClick: () -> Void
    let onDeleteClick: () -> Void
    let onShareClick: () -> Void

    @State private var pulse = false

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM d, HH:mm"
        return df
    }()

    var body: some View {
        let totalSec = max(0, track.durationMs / 1000)
        let durationText = String(format: "%d:%02d", totalSec / 60, totalSec % 60)
        let dateText = Self.dateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(track.createdAt) / 1000.0))

        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onPlayToggle) {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(isPlaying ? AppTheme.backgroundDark : .white)
                        .frame(width: 42, height: 42)
                        .background(isPlaying ? AppTheme.amberAccent : AppTheme.controlTileDark)
                        .overlay(Circle().stroke(isPlaying ? Color.white : AppTheme.borderDark, lineWidth: 1))
                        .clipShape(Circle())
                        .scaleEffect(isPlaying && pulse ? 1.12 : 1.0)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(AppTheme.textPrimary)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        Text(track.packId.replacingOccurrences(of: "_", with: " ").uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(AppTheme.amberAccent)
                        Text("• \(durationText) • \(dateText)")
                            .font(.system(size: 10))
                            .foregroundColor(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                HStack(spacing: 10) {
                    Button(action: onShareClick) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                    Button(action: onRenameClick) {
                        Image(systemName: "pencil")
                            .font(.system(size: 15))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                    Button(action: onDeleteClick) {
                        Image(systemName: "trash")
                            .font(.system(size: 15))
                            .foregroundColor(Color(hex: "#FF5252"))
                    }
                }
            }

            WaveformThumbnailView(bars: waveformBars, progress: isPlaying ? progress : 0.0)
        }
        .padding(14)
        .background(AppTheme.surfaceDark)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(isPlaying ? AppTheme.amberAccent.opacity(0.5) : AppTheme.borderDark, lineWidth: 1)
        )
        .cornerRadius(14)
        .onChange(of: isPlaying) { active in
            withAnimation(active ? .easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default) {
                pulse = active
            }
        }
    }
}

struct WaveformThumbnailView: View {
    let bars: [Float]
    let progress: Float

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                guard !bars.isEmpty else { return }
                let count = bars.count
                let spacing: CGFloat = 2
                let totalSpacing = CGFloat(count - 1) * spacing
                let barWidth = max(1.5, (size.width - totalSpacing) / CGFloat(count))
                let midY = size.height / 2.0
                let activeIdx = min(count, max(0, Int(progress * Float(count))))

                for i in 0..<count {
                    let amp = CGFloat(min(1.0, max(0.1, bars[i])))
                    let barHeight = max(4.0, size.height * 0.85 * amp)
                    let left = CGFloat(i) * (barWidth + spacing)
                    let top = midY - (barHeight / 2.0)
                    let rect = CGRect(x: left, y: top, width: barWidth, height: barHeight)
                    let color = (i <= activeIdx && progress > 0.001) ? AppTheme.amberAccent : Color(hex: "#323642")
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: barWidth / 2.0),
                        with: .color(color)
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: 36)
    }
}
