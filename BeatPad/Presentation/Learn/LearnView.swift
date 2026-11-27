import SwiftUI

struct LearnView: View {
    @ObservedObject var viewModel: LearnViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    let onLessonSelected: (Lesson) -> Void

    private let filters = ["ALL", "TRAP", "HOUSE"]

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.string("learn_title", language: preferences.appLanguage))
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(AppTheme.textPrimary)
                    Text(L10n.string("learn_subtitle", language: preferences.appLanguage))
                        .font(.system(size: 12))
                        .foregroundColor(AppTheme.textSecondary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filters, id: \.self) { filter in
                            let isSelected = viewModel.selectedFilter.caseInsensitiveCompare(filter) == .orderedSame
                            Button {
                                viewModel.setFilter(filter)
                            } label: {
                                Text(filter)
                                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                    .foregroundColor(isSelected ? AppTheme.backgroundDark : AppTheme.textSecondary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(isSelected ? AppTheme.amberAccent : AppTheme.surfaceDark)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(isSelected ? AppTheme.amberAccent : AppTheme.borderDark, lineWidth: 1)
                                    )
                                    .cornerRadius(8)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if viewModel.isLoading {
                    Spacer()
                    HStack {
                        Spacer()
                        ProgressView().tint(AppTheme.amberAccent)
                        Spacer()
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.filteredLessons) { item in
                                LessonCardView(
                                    item: item,
                                    startLabel: L10n.string("start_lesson", language: preferences.appLanguage),
                                    onSelect: { onLessonSelected(item.lesson) }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                }
            }
        }
        .onAppear {
            viewModel.loadLessons()
        }
    }
}

private struct LessonCardView: View {
    let item: LessonItemUI
    let startLabel: String
    let onSelect: () -> Void

    var body: some View {
        let lesson = item.lesson
        let isTrap = lesson.packId.localizedCaseInsensitiveContains("trap")
        let badgeColor = isTrap ? Color(hex: "#FF2A6D") : Color(hex: "#3A86FF")

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isTrap ? "NEON TRAP" : "DEEP HOUSE")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(badgeColor.opacity(0.2))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(badgeColor.opacity(0.6), lineWidth: 1))
                    .cornerRadius(6)

                Spacer()

                HStack(spacing: 3) {
                    ForEach(1...3, id: \.self) { star in
                        Image(systemName: star <= item.stars ? "star.fill" : "star")
                            .font(.system(size: 14))
                            .foregroundColor(star <= item.stars ? AppTheme.amberAccent : AppTheme.textSecondary.opacity(0.4))
                    }
                }
            }

            Text(lesson.title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)

            Text(lesson.description)
                .font(.system(size: 12))
                .foregroundColor(AppTheme.textSecondary)
                .lineLimit(2)

            HStack {
                Text("\(lesson.bpm) BPM • \(lesson.durationBars) Bars • \(lesson.hits.count) Hits")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.textSecondary)

                Spacer()

                Button(action: onSelect) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(startLabel)
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(AppTheme.backgroundDark)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(AppTheme.amberAccent)
                    .cornerRadius(8)
                }
            }
        }
        .padding(16)
        .background(AppTheme.surfaceDark)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.borderDark, lineWidth: 1))
        .cornerRadius(14)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}
