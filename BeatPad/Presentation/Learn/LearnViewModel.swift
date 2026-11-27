import Foundation

struct LessonItemUI: Identifiable, Equatable {
    let lesson: Lesson
    let stars: Int

    var id: String { lesson.id }
}

@MainActor
final class LearnViewModel: ObservableObject {
    @Published private(set) var lessons: [LessonItemUI] = []
    @Published var selectedFilter: String = "ALL"
    @Published private(set) var isLoading = true

    private let lessonRepository: AssetLessonRepository

    init(lessonRepository: AssetLessonRepository = AssetLessonRepository()) {
        self.lessonRepository = lessonRepository
        loadLessons()
    }

    func loadLessons() {
        isLoading = true
        let raw = lessonRepository.getLessons()
        lessons = raw.map { lesson in
            LessonItemUI(lesson: lesson, stars: lessonRepository.getLessonStars(lessonId: lesson.id))
        }
        isLoading = false
    }

    func setFilter(_ filter: String) {
        selectedFilter = filter
    }

    var filteredLessons: [LessonItemUI] {
        lessons.filter { item in
            switch selectedFilter.uppercased() {
            case "TRAP": return item.lesson.packId.localizedCaseInsensitiveContains("trap")
            case "HOUSE": return item.lesson.packId.localizedCaseInsensitiveContains("house")
            default: return true
            }
        }
    }
}
