import SwiftUI

struct LaunchpadView: View {
    @ObservedObject var viewModel: PadViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    let onOpenPacks: () -> Void
    let onOpenLoopEditor: () -> Void
    let onOpenTutorial: (String) -> Void
    let onOpenSettings: () -> Void

    @State private var showSamplerSheet = false

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(spacing: 8) {
                topBar

                if let pack = viewModel.pack {
                    ControlRowView(
                        currentBpm: viewModel.currentBpm,
                        basePackBpm: pack.bpm,
                        currentSide: viewModel.currentSide,
                        isMetronomeActive: viewModel.isMetronomeActive,
                        isQuantizeEnabled: viewModel.isQuantizeEnabled,
                        isRecording: viewModel.isRecording,
                        recordingDurationMs: viewModel.recordingDurationMs,
                        onBpmSelected: { viewModel.setBpm($0) },
                        onSideToggle: { viewModel.toggleSide() },
                        onMetronomeToggle: { viewModel.toggleMetronome() },
                        onQuantizeToggle: { viewModel.setQuantizeEnabled(!viewModel.isQuantizeEnabled) },
                        onRecordToggle: { viewModel.toggleRecord() },
                        onLoopEditorClick: onOpenLoopEditor
                    )
                }

                if viewModel.isLoading || !viewModel.isPreloaded || viewModel.pack == nil {
                    Spacer()
                    ProgressView()
                        .tint(AppTheme.amberAccent)
                        .scaleEffect(1.2)
                    Text("Loading audio pack...")
                        .font(.caption)
                        .foregroundColor(AppTheme.textSecondary)
                        .padding(.top, 8)
                    Spacer()
                } else if let pack = viewModel.pack {
                    Spacer(minLength: 4)
                    PadGridView(
                        pads: pack.pads,
                        currentSide: viewModel.currentSide,
                        pressedPadIds: viewModel.pressedPadIds,
                        activeLoops: viewModel.activeLoops,
                        pendingLoops: viewModel.pendingLoops,
                        onPadDown: { viewModel.onPadDown(index: $0) },
                        onPadUp: { viewModel.onPadUp(index: $0) }
                    )
                    Spacer(minLength: 4)
                }
            }

            if viewModel.isRendering {
                RenderingProgressOverlay(progress: viewModel.renderProgress)
            }
        }
        .sheet(isPresented: $viewModel.showSaveDialog) {
            SaveRecordingSheet(
                defaultName: viewModel.defaultTrackName,
                durationMs: viewModel.recordingDurationMs,
                eventCount: viewModel.recordedEventCount,
                onSave: { viewModel.saveTrack(named: $0) },
                onDiscard: { viewModel.discardRecording() }
            )
        }
        .sheet(isPresented: $showSamplerSheet) {
            SamplerSheetView(
                onSampleAssigned: { updatedPack in
                    viewModel.loadPack(packId: updatedPack.id)
                }
            )
        }
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 4) {
                Button(action: onOpenPacks) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                        .frame(width: 34, height: 34)
                }

                Button {
                    showSamplerSheet = true
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppTheme.amberAccent)
                        .frame(width: 34, height: 34)
                }
            }

            Spacer()

            VStack(spacing: 2) {
                Text(viewModel.pack?.name ?? AppConfig.appName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(AppTheme.textPrimary)
                    .lineLimit(1)
                if let pack = viewModel.pack {
                    let sideTitle = viewModel.currentSide == .sideA
                        ? L10n.string("side_a", language: preferences.appLanguage)
                        : L10n.string("side_b", language: preferences.appLanguage)
                    Text("\(pack.genre) • \(sideTitle)")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textSecondary)
                } else {
                    Text("Loading...")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textSecondary)
                }
            }

            Spacer()

            HStack(spacing: 4) {
                Button {
                    onOpenTutorial(viewModel.pack?.id ?? "neon_trap")
                } label: {
                    Text("Tutorial")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(AppTheme.amberAccent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 6)
                }

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(AppTheme.textSecondary)
                        .frame(width: 34, height: 34)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }
}
