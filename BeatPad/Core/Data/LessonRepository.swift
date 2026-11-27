import Foundation

protocol LessonRepositoryProtocol {
    func getLessons() -> [Lesson]
    func getLessonsForPack(packId: String) -> [Lesson]
    func getLesson(lessonId: String) -> Lesson?
    func getLessonStars(lessonId: String) -> Int
    func saveLessonStars(lessonId: String, stars: Int)
}

final class AssetLessonRepository: LessonRepositoryProtocol {
    private static let lessonFiles = [
        "lessons/trap_1.json",
        "lessons/trap_2.json",
        "lessons/trap_3.json",
        "lessons/house_1.json",
        "lessons/house_2.json",
        "lessons/house_3.json"
    ]

    private let bundle: Bundle
    private let preferences: UserPreferencesRepository
    private var cachedLessons: [Lesson]?

    init(
        bundle: Bundle = .main,
        preferences: UserPreferencesRepository = .shared
    ) {
        self.bundle = bundle
        self.preferences = preferences
    }

    func getLessons() -> [Lesson] {
        if let cachedLessons {
            return cachedLessons
        }
        var loaded: [Lesson] = []
        for file in Self.lessonFiles {
            if let url = AssetLocator.url(for: file, bundle: bundle),
               let data = try? Data(contentsOf: url),
               let lesson = try? JSONDecoder().decode(Lesson.self, from: data) {
                loaded.append(lesson)
            }
        }
        cachedLessons = loaded
        return loaded
    }

    func getLessonsForPack(packId: String) -> [Lesson] {
        let lower = packId.lowercased()
        let normalized: String
        switch lower {
        case "trap": normalized = "neon_trap"
        case "house": normalized = "deep_house"
        default: normalized = lower
        }
        return getLessons().filter {
            $0.packId.lowercased() == normalized || $0.packId.lowercased() == lower
        }
    }

    func getLesson(lessonId: String) -> Lesson? {
        getLessons().first { $0.id == lessonId }
    }

    func getLessonStars(lessonId: String) -> Int {
        preferences.lessonStars(for: lessonId)
    }

    func saveLessonStars(lessonId: String, stars: Int) {
        preferences.saveLessonStars(for: lessonId, stars: stars)
    }
}
