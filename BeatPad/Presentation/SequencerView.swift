import SwiftUI

struct SequencerView: View {
    @StateObject private var viewModel: LoopEditorViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    @Environment(\.dismiss) private var dismiss
    @State private var isBpmExpanded = false

    init(pack: SoundPack, preferences: UserPreferencesRepository = .shared) {
        _viewModel = StateObject(wrappedValue: LoopEditorViewModel(pack: pack))
        self.preferences = preferences
    }

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(spacing: 6) {
                topBar

                HStack {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isBpmExpanded.toggle()
                        }
                    } label: {
                        Text("BPM: \(viewModel.pattern.bpm) (Tap to adjust)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(isBpmExpanded ? AppTheme.amberAccent : AppTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isBpmExpanded ? AppTheme.amberAccent.opacity(0.2) : AppTheme.surfaceDark)
                            .cornerRadius(8)
                    }

                    Spacer()

                    Text("16 Steps / 4 Beats")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textSecondary)
                }
                .padding(.horizontal, 12)

                if isBpmExpanded {
                    BpmStripView(
                        basePackBpm: viewModel.pack.bpm,
                        currentBpm: viewModel.pattern.bpm,
                        onSelect: { viewModel.setBpm($0) }
                    )
                    .padding(.horizontal, 12)
                }

                LoopStepGridView(
                    pads: viewModel.pack.pads,
                    pattern: viewModel.pattern,
                    currentStep: viewModel.currentStep,
                    isPlaying: viewModel.isPlaying,
                    onStepToggle: { padIndex, step in
                        viewModel.toggleStep(padIndex: padIndex, step: step)
                    }
                )

                LoopControlBarView(
                    isPlaying: viewModel.isPlaying,
                    isMetronomeActive: viewModel.isMetronomeActive,
                    swingPercent: viewModel.pattern.swingPercent,
                    clearLabel: L10n.string("delete", language: preferences.appLanguage),
                    swingLabel: L10n.string("swing_label", language: preferences.appLanguage),
                    onPlayToggle: { viewModel.togglePlay() },
                    onClear: { viewModel.clearPattern() },
                    onMetronomeToggle: { viewModel.toggleMetronome() },
                    onSwingChange: { viewModel.setSwing($0) }
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }

            if viewModel.isRendering {
                RenderingProgressOverlay(progress: viewModel.renderProgress)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear {
            viewModel.stopPlayback()
        }
        .alert("Loop Sequencer", isPresented: Binding(
            get: { viewModel.saveMessage != nil },
            set: { if !$0 { viewModel.saveMessage = nil } }
        )) {
            Button(L10n.string("continue_btn", language: preferences.appLanguage), role: .cancel) {
                viewModel.saveMessage = nil
            }
        } message: {
            Text(viewModel.saveMessage ?? "")
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                viewModel.stopPlayback()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .frame(width: 38, height: 38)
            }

            Spacer()

            VStack(spacing: 2) {
                Text(L10n.string("mode_sequencer", language: preferences.appLanguage))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppTheme.textPrimary)
                Text("\(viewModel.pack.name) • \(viewModel.pattern.bpm) BPM")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.textSecondary)
            }

            Spacer()

            Button {
                viewModel.saveAsTrack()
            } label: {
                Image(systemName: "square.and.arrow.down.fill")
                    .font(.system(size: 18))
                    .foregroundColor(AppTheme.amberAccent)
                    .frame(width: 38, height: 38)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }
}
