import Foundation
import Combine

final class UserPreferencesRepository: ObservableObject {
    static let shared = UserPreferencesRepository()

    private enum Keys {
        static let lastPackId = "last_pack_id"
        static let hapticsEnabled = "haptics_enabled"
        static let quantizeDefault = "quantize_default"
        static let latencyOffsetMs = "latency_offset_ms"
        static let appLanguage = "app_language"
    }

    private let defaults: UserDefaults

    @Published var lastPackId: String {
        didSet { defaults.set(lastPackId, forKey: Keys.lastPackId) }
    }
    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }
    @Published var quantizeDefault: Bool {
        didSet { defaults.set(quantizeDefault, forKey: Keys.quantizeDefault) }
    }
    @Published var latencyOffsetMs: Int {
        didSet {
            let clamped = min(100, max(-100, latencyOffsetMs))
            if clamped != latencyOffsetMs {
                latencyOffsetMs = clamped
            } else {
                defaults.set(clamped, forKey: Keys.latencyOffsetMs)
            }
        }
    }
    @Published var appLanguage: String {
        didSet { defaults.set(appLanguage, forKey: Keys.appLanguage) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.lastPackId = defaults.string(forKey: Keys.lastPackId) ?? "trap"
        if defaults.object(forKey: Keys.hapticsEnabled) != nil {
            self.hapticsEnabled = defaults.bool(forKey: Keys.hapticsEnabled)
        } else {
            self.hapticsEnabled = true
        }
        if defaults.object(forKey: Keys.quantizeDefault) != nil {
            self.quantizeDefault = defaults.bool(forKey: Keys.quantizeDefault)
        } else {
            self.quantizeDefault = true
        }
        let storedLatency = defaults.integer(forKey: Keys.latencyOffsetMs)
        self.latencyOffsetMs = min(100, max(-100, storedLatency))
        self.appLanguage = defaults.string(forKey: Keys.appLanguage) ?? "SYSTEM"
    }

    func lessonStars(for lessonId: String) -> Int {
        defaults.integer(forKey: "stars_\(lessonId)")
    }

    func saveLessonStars(for lessonId: String, stars: Int) {
        let current = lessonStars(for: lessonId)
        if stars > current {
            defaults.set(stars, forKey: "stars_\(lessonId)")
        }
    }
}

enum L10n {
    static func string(_ key: String, language: String? = nil) -> String {
        let code = language ?? UserPreferencesRepository.shared.appLanguage
        let bundle = localizedBundle(for: code)
        let localized = bundle.localizedString(forKey: key, value: nil, table: nil)
        if localized != key {
            return localized
        }
        if let fallbackBundle = localizedBundle(for: "en") as Bundle? {
            return fallbackBundle.localizedString(forKey: key, value: key, table: nil)
        }
        return key
    }

    private static func localizedBundle(for languageCode: String) -> Bundle {
        let resolved: String?
        if languageCode == "SYSTEM" {
            let preferred = Locale.preferredLanguages.first ?? "en"
            resolved = preferred.hasPrefix("vi") ? "vi" : "en"
        } else {
            resolved = languageCode
        }
        if let code = resolved,
           let path = Bundle.main.path(forResource: code, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        return .main
    }
}
