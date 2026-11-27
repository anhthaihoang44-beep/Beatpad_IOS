import SwiftUI

struct LessonPadCellView: View {
    let pad: PadInfo
    let isLit: Bool
    let isUsed: Bool
    let isNextTarget: Bool
    let upcomingHits: Int
    let onPadDown: () -> Void
    let onPadUp: () -> Void

    @State private var pulseRing = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(isLit ? pad.color : pad.color.opacity(0.35))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(isLit ? Color.white : pad.color.opacity(0.6), lineWidth: isLit ? 2 : 1)
                )

            if isNextTarget {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white, lineWidth: 3)
                    .scaleEffect(pulseRing ? 1.07 : 1.0)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true)) {
                            pulseRing = true
                        }
                    }
                    .onDisappear { pulseRing = false }
            }

            if upcomingHits > 0 {
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 3) {
                            ForEach(0..<min(4, upcomingHits), id: \.self) { _ in
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(7)
                    }
                    Spacer()
                }
            }

            Text(pad.name)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .padding(6)

            PadTouchTrigger(onDown: onPadDown, onUp: onPadUp)
                .cornerRadius(16)
        }
        .aspectRatio(1.0, contentMode: .fit)
        .scaleEffect(isLit ? 0.96 : 1.0)
        .opacity(isUsed ? 1.0 : 0.25)
        .animation(.easeOut(duration: 0.08), value: isLit)
    }
}

struct HitRatingPopupView: View {
    let rating: HitRating?
    let language: String

    var body: some View {
        if let rating {
            let (title, color): (String, Color) = {
                switch rating {
                case .perfect: return (L10n.string("hit_perfect", language: language), AppTheme.perfectMint)
                case .good: return (L10n.string("hit_good", language: language), AppTheme.amberAccent)
                case .miss: return (L10n.string("hit_miss", language: language), AppTheme.missPink)
                }
            }()

            Text(title)
                .font(.system(size: 13, weight: .black))
                .foregroundColor(color)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(AppTheme.backgroundDark.opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 1.5))
                .cornerRadius(8)
                .transition(.scale.combined(with: .opacity))
        }
    }
}

struct LessonScoreSheetView: View {
    let result: LessonResult
    let language: String
    let onRetry: () -> Void
    let onDone: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(L10n.string("lesson_complete", language: language))
                    .font(.system(size: 20, weight: .black))
                    .foregroundColor(AppTheme.textPrimary)

                HStack(spacing: 10) {
                    ForEach(1...3, id: \.self) { star in
                        Image(systemName: star <= result.stars ? "star.fill" : "star")
                            .font(.system(size: 36))
                            .foregroundColor(star <= result.stars ? AppTheme.amberAccent : AppTheme.textSecondary.opacity(0.4))
                    }
                }

                VStack(spacing: 2) {
                    Text("\(result.accuracyPercent)%")
                        .font(.system(size: 42, weight: .black))
                        .foregroundColor(AppTheme.amberAccent)
                    Text("ACCURACY")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(2)
                        .foregroundColor(AppTheme.textSecondary)
                }

                HStack {
                    statItem(label: "PERFECT", count: result.perfectHits, color: AppTheme.perfectMint)
                    Spacer()
                    statItem(label: "GOOD", count: result.goodHits, color: AppTheme.amberAccent)
                    Spacer()
                    statItem(label: "MISS", count: result.missHits, color: AppTheme.missPink)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(AppTheme.backgroundDark)
                .cornerRadius(10)

                HStack(spacing: 12) {
                    Button(action: onRetry) {
                        Text(L10n.string("retry", language: language))
                            .fontWeight(.bold)
                            .foregroundColor(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(AppTheme.controlTileDark)
                            .cornerRadius(10)
                    }
                    Button(action: onDone) {
                        Text(L10n.string("continue_btn", language: language))
                            .fontWeight(.bold)
                            .foregroundColor(AppTheme.backgroundDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(AppTheme.amberAccent)
                            .cornerRadius(10)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 330)
            .background(AppTheme.surfaceDark)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppTheme.borderDark, lineWidth: 1))
            .cornerRadius(20)
        }
    }

    private func statItem(label: String, count: Int, color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(AppTheme.textSecondary)
        }
    }
}
