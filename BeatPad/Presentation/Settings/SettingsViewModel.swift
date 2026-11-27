import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct BackupZipDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.zip] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var hapticsEnabled: Bool
    @Published var quantizeDefault: Bool
    @Published var latencyOffsetMs: Int
    @Published var language: String
    @Published private(set) var isBackingUp = false
    @Published private(set) var isRestoring = false
    @Published var statusMessage: String?

    private let preferences: UserPreferencesRepository
    private let audioEngine: AudioEngine
    private let backupManager: BackupRestoreManager

    init(
        preferences: UserPreferencesRepository = .shared,
        audioEngine: AudioEngine = .shared,
        backupManager: BackupRestoreManager = BackupRestoreManager()
    ) {
        self.preferences = preferences
        self.audioEngine = audioEngine
        self.backupManager = backupManager

        self.hapticsEnabled = preferences.hapticsEnabled
        self.quantizeDefault = preferences.quantizeDefault
        self.latencyOffsetMs = preferences.latencyOffsetMs
        self.language = preferences.appLanguage
    }

    func setHapticsEnabled(_ enabled: Bool) {
        hapticsEnabled = enabled
        preferences.hapticsEnabled = enabled
    }

    func setQuantizeDefault(_ enabled: Bool) {
        quantizeDefault = enabled
        preferences.quantizeDefault = enabled
        audioEngine.setQuantizeEnabled(enabled)
    }

    func setLatencyOffsetMs(_ offsetMs: Int) {
        let clamped = min(100, max(-100, offsetMs))
        latencyOffsetMs = clamped
        preferences.latencyOffsetMs = clamped
    }

    func setLanguage(_ code: String) {
        language = code
        preferences.appLanguage = code
    }

    func testAudioClick() {
        audioEngine.playMetronomeTick(isAccent: true)
    }

    func buildExportDocument() async -> BackupZipDocument? {
        isBackingUp = true
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("BeatPad_Backup_\(Int(Date().timeIntervalSince1970)).zip")
        let result = await backupManager.exportBackup(to: tempURL)
        isBackingUp = false

        switch result {
        case .success(let count):
            let data = (try? Data(contentsOf: tempURL)) ?? Data()
            try? FileManager.default.removeItem(at: tempURL)
            statusMessage = "Backup ready (\(count) items)"
            return BackupZipDocument(data: data)
        case .failure(let error):
            statusMessage = "Failed to export backup: \(error.localizedDescription)"
            return nil
        }
    }

    func importBackup(from url: URL) {
        isRestoring = true
        Task {
            let result = await backupManager.importBackup(from: url)
            isRestoring = false
            switch result {
            case .success(let count):
                statusMessage = "Restored \(count) items from backup!"
            case .failure(let error):
                statusMessage = "Failed to restore backup: \(error.localizedDescription)"
            }
        }
    }
}
