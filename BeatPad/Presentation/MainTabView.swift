import SwiftUI

enum AppRoute: Hashable {
    case loopEditor
    case lessonArena(Lesson)
    case settings
}

struct MainTabView: View {
    @ObservedObject var padViewModel: PadViewModel
    @StateObject private var libraryViewModel = LibraryViewModel()
    @StateObject private var learnViewModel = LearnViewModel()
    @StateObject private var tracksViewModel = TracksViewModel()
    @StateObject private var settingsViewModel = SettingsViewModel()
    @ObservedObject private var preferences = UserPreferencesRepository.shared

    @State private var selectedTab: Int = 1 // Default to Play deck
    @State private var navigationPath = NavigationPath()

    var body: some View {
        NavigationStack(path: $navigationPath) {
            TabView(selection: $selectedTab) {
                LibraryView(
                    viewModel: libraryViewModel,
                    preferences: preferences,
                    onPackSelected: { packId in
                        padViewModel.loadPack(packId: packId)
                        selectedTab = 1
                    }
                )
                .tabItem {
                    Label(L10n.string("library", language: preferences.appLanguage), systemImage: "square.grid.2x2.fill")
                }
                .tag(0)

                LaunchpadView(
                    viewModel: padViewModel,
                    preferences: preferences,
                    onOpenPacks: { selectedTab = 0 },
                    onOpenLoopEditor: { navigationPath.append(AppRoute.loopEditor) },
                    onOpenTutorial: { packId in
                        let filter: String
                        if packId.localizedCaseInsensitiveContains("trap") {
                            filter = "TRAP"
                        } else if packId.localizedCaseInsensitiveContains("house") {
                            filter = "HOUSE"
                        } else {
                            filter = "ALL"
                        }
                        learnViewModel.setFilter(filter)
                        selectedTab = 2
                    },
                    onOpenSettings: { navigationPath.append(AppRoute.settings) }
                )
                .tabItem {
                    Label(L10n.string("play", language: preferences.appLanguage), systemImage: "play.circle.fill")
                }
                .tag(1)

                LearnView(
                    viewModel: learnViewModel,
                    preferences: preferences,
                    onLessonSelected: { lesson in
                        navigationPath.append(AppRoute.lessonArena(lesson))
                    }
                )
                .tabItem {
                    Label(L10n.string("learn", language: preferences.appLanguage), systemImage: "graduationcap.fill")
                }
                .tag(2)

                TracksView(
                    viewModel: tracksViewModel,
                    preferences: preferences
                )
                .tabItem {
                    Label(L10n.string("my_tracks", language: preferences.appLanguage), systemImage: "music.note.list")
                }
                .tag(3)
            }
            .tint(AppTheme.amberAccent)
            .toolbarBackground(AppTheme.backgroundDark, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .loopEditor:
                    if let pack = padViewModel.pack {
                        SequencerView(pack: pack, preferences: preferences)
                    } else {
                        Color.clear.onAppear { navigationPath.removeLast() }
                    }
                case .lessonArena(let lesson):
                    LessonArenaView(
                        lesson: lesson,
                        preferences: preferences,
                        onFinished: { learnViewModel.loadLessons() }
                    )
                case .settings:
                    SettingsView(viewModel: settingsViewModel, preferences: preferences)
                }
            }
        }
    }
}
