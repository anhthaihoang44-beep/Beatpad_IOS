import SwiftUI

struct LibraryView: View {
    @ObservedObject var viewModel: LibraryViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    let onPackSelected: (String) -> Void

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "music.note.house.fill")
                        .font(.system(size: 22))
                        .foregroundColor(AppTheme.amberAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.string("packs_title", language: preferences.appLanguage))
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(AppTheme.textPrimary)
                        Text(L10n.string("packs_subtitle", language: preferences.appLanguage))
                            .font(.system(size: 11))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if viewModel.isLoading {
                    Spacer()
                    HStack {
                        Spacer()
                        ProgressView().tint(AppTheme.amberAccent)
                        Spacer()
                    }
                    Spacer()
                } else {
                    let newPacks = viewModel.packs.filter { $0.isNew }
                    let genres = Array(NSOrderedSet(array: viewModel.packs.map { $0.genre })) as? [String] ?? []

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            if !newPacks.isEmpty {
                                sectionHeader(title: "New Releases", actionText: "See All") {
                                    viewModel.selectedFilter = nil
                                }
                                packCarousel(packs: newPacks)
                            }

                            ForEach(genres, id: \.self) { genre in
                                let genrePacks = viewModel.packs.filter { $0.genre == genre }
                                sectionHeader(title: genre, actionText: "\(genrePacks.count) packs", action: nil)
                                packCarousel(packs: genrePacks)
                            }
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
        }
        .onAppear {
            viewModel.loadPacks()
        }
        .onDisappear {
            viewModel.stopPreview()
        }
    }

    private func sectionHeader(title: String, actionText: String?, action: (() -> Void)?) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)
            Spacer()
            if let actionText {
                if let action {
                    Button(action: action) {
                        Text(actionText)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(AppTheme.amberAccent)
                    }
                } else {
                    Text(actionText)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(AppTheme.textSecondary)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func packCarousel(packs: [SoundPack]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(packs) { pack in
                    PackCardView(
                        pack: pack,
                        isPreviewing: viewModel.previewingPackId == pack.id,
                        onPackClick: {
                            viewModel.selectPack(pack.id)
                            onPackSelected(pack.id)
                        },
                        onPreviewToggle: {
                            viewModel.togglePreview(pack: pack)
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

struct PackCardView: View {
    let pack: SoundPack
    let isPreviewing: Bool
    let onPackClick: () -> Void
    let onPreviewToggle: () -> Void

    @State private var pulse = false

    var body: some View {
        let primaryColor = Color(hex: pack.colorPrimary)
        let secondaryColor = Color(hex: pack.colorSecondary)

        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [primaryColor, secondaryColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .aspectRatio(1.0, contentMode: .fit)

                Image(systemName: "waveform")
                    .font(.system(size: 46, weight: .light))
                    .foregroundColor(.white.opacity(0.25))

                VStack {
                    HStack {
                        Spacer()
                        if pack.isNew {
                            Text("NEW")
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(AppTheme.backgroundDark)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(AppTheme.amberAccent)
                                .cornerRadius(6)
                        }
                    }
                    Spacer()
                    HStack {
                        Text("\(pack.bpm) BPM")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55))
                            .cornerRadius(6)

                        Spacer()

                        Button(action: onPreviewToggle) {
                            Image(systemName: isPreviewing ? "stop.fill" : "play.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(isPreviewing ? AppTheme.backgroundDark : .white)
                                .frame(width: 34, height: 34)
                                .background(isPreviewing ? AppTheme.amberAccent : Color.black.opacity(0.72))
                                .overlay(Circle().stroke(isPreviewing ? Color.white : AppTheme.borderDark, lineWidth: 1))
                                .clipShape(Circle())
                                .scaleEffect(isPreviewing && pulse ? 1.14 : 1.0)
                        }
                    }
                }
                .padding(8)
            }

            Text(pack.name)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)
                .lineLimit(1)

            Text(pack.producer)
                .font(.system(size: 10))
                .foregroundColor(AppTheme.textSecondary)
                .lineLimit(1)

            Text("\(pack.genre) • \(pack.key)")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(primaryColor)
                .lineLimit(1)
        }
        .padding(10)
        .frame(width: 162)
        .background(AppTheme.surfaceDark)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.borderDark, lineWidth: 1))
        .cornerRadius(16)
        .contentShape(Rectangle())
        .onTapGesture(perform: onPackClick)
        .onChange(of: isPreviewing) { active in
            withAnimation(active ? .easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default) {
                pulse = active
            }
        }
    }
}
