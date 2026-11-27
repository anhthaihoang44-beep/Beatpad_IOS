import SwiftUI

struct LessonArenaView: View {
    @StateObject private var viewModel: LessonArenaViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    let onFinished: () -> Void
    @Environment(\.dismiss) private var dismiss

    init(
        lesson: Lesson,
        preferences: UserPreferencesRepository = .shared,
        onFinished: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(wrappedValue: LessonArenaViewModel(lesson: lesson))
        self.preferences = preferences
        self.onFinished = onFinished
    }

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(spacing: 8) {
                topBar
                tabSelector

                ZStack {
                    HitRatingPopupView(rating: viewModel.lastRating, language: preferences.appLanguage)
                }
                .frame(height: 30)

                if let pack = viewModel.pack {
                    Spacer(minLength: 4)
                    padGrid(pack: pack)
                    Spacer(minLength: 4)
                } else {
                    Spacer()
                    ProgressView().tint(AppTheme.amberAccent)
                    Spacer()
                }

                bottomControls
            }

            if let result = viewModel.completedResult {
                LessonScoreSheetView(
                    result: result,
                    language: preferences.appLanguage,
                    onRetry: { viewModel.retry() },
                    onDone: {
                        onFinished()
                        dismiss()
                    }
                )
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .onDisappear {
            viewModel.stopSession()
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                viewModel.stopSession()
                onFinished()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .frame(width: 38, height: 38)
            }

            Spacer()

            VStack(spacing: 2) {
                Text(viewModel.lesson.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("\(viewModel.pack?.name ?? "") • \(viewModel.lesson.bpm) BPM")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.textSecondary)
            }

            Spacer()

            Text("\(viewModel.runningAccuracy)%")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(AppTheme.amberAccent)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(AppTheme.amberAccent.opacity(0.15))
                .cornerRadius(8)
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private var tabSelector: some View {
        HStack(spacing: 6) {
            tabPill(title: "LISTEN", tab: .listen)
            tabPill(title: "PLAY", tab: .play)
        }
        .padding(3)
        .background(AppTheme.surfaceDark)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppTheme.borderDark, lineWidth: 1))
        .cornerRadius(10)
        .padding(.horizontal, 16)
    }

    private func tabPill(title: String, tab: LessonTab) -> some View {
        let isActive = viewModel.activeTab == tab
        return Button {
            viewModel.switchTab(tab)
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(isActive ? AppTheme.backgroundDark : AppTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isActive ? AppTheme.amberAccent : Color.clear)
                .cornerRadius(8)
        }
    }

    private func padGrid(pack: SoundPack) -> some View {
        VStack(spacing: 8) {
            ForEach(0..<AppConfig.gridRows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<AppConfig.gridColumns, id: \.self) { col in
                        let padIndex = row * AppConfig.gridColumns + col
                        if let pad = pack.pads.first(where: { $0.index == padIndex }) {
                            LessonPadCellView(
                                pad: pad,
                                isLit: viewModel.activeLitPads.contains(padIndex),
                                isUsed: viewModel.activeTab == .listen || viewModel.usedPadIndices.contains(padIndex),
                                isNextTarget: viewModel.activeTab == .play && viewModel.nextTargetHit?.padIndex == padIndex,
                                upcomingHits: viewModel.upcomingHitsPerPad[padIndex] ?? 0,
                                onPadDown: { viewModel.onPadDown(padIndex: padIndex) },
                                onPadUp: { viewModel.onPadUp(padIndex: padIndex) }
                            )
                        } else {
                            Color.clear.aspectRatio(1.0, contentMode: .fit)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private var bottomControls: some View {
        let progress = min(1.0, max(0.0, Double(viewModel.currentTimeMs) / Double(max(1, viewModel.totalDurationMs))))
        return VStack(spacing: 10) {
            ProgressView(value: progress)
                .progressViewStyle(.linear)
                .tint(AppTheme.amberAccent)

            HStack(spacing: 16) {
                Button {
                    viewModel.togglePlayPause()
                } label: {
                    Image(systemName: viewModel.isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 20))
                        .foregroundColor(AppTheme.amberAccent)
                        .frame(width: 46, height: 46)
                        .background(AppTheme.surfaceDark)
                        .cornerRadius(12)
                }

                Button {
                    viewModel.retry()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 19))
                        .foregroundColor(AppTheme.textSecondary)
                        .frame(width: 46, height: 46)
                        .background(AppTheme.surfaceDark)
                        .cornerRadius(12)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
