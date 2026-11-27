import Foundation

final class BackupRestoreManager {
    private let rootDirectory: URL
    private let trackRepository: TrackRepository

    init(
        rootDirectory: URL? = nil,
        trackRepository: TrackRepository = .shared
    ) {
        self.rootDirectory = rootDirectory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.trackRepository = trackRepository
    }

    func exportBackup(to destinationURL: URL) async -> Result<Int, Error> {
        let tracks = trackRepository.allTracksSnapshot()
        let rootDir = self.rootDirectory
        let repo = self.trackRepository
        return await Task.detached(priority: .userInitiated) {
            Result {
                var entries: [ZipArchiveEntry] = []

                let metadataData = try JSONEncoder().encode(tracks)
                entries.append(ZipArchiveEntry(name: "tracks_metadata.json", data: metadataData))

                for track in tracks {
                    let wavURL = repo.resolvedFileURL(for: track)
                    if let wavData = try? Data(contentsOf: wavURL) {
                        entries.append(ZipArchiveEntry(name: "recordings/\(wavURL.lastPathComponent)", data: wavData))
                    }
                }

                let myPadsURL = rootDir.appendingPathComponent("custom_packs/my_pads.json")
                if let myPadsData = try? Data(contentsOf: myPadsURL) {
                    entries.append(ZipArchiveEntry(name: "custom_packs/my_pads.json", data: myPadsData))
                }

                let customSamplesDir = rootDir.appendingPathComponent("custom_samples", isDirectory: true)
                if let sampleFiles = try? FileManager.default.contentsOfDirectory(
                    at: customSamplesDir,
                    includingPropertiesForKeys: nil
                ) {
                    for url in sampleFiles where !url.hasDirectoryPath {
                        if let sampleData = try? Data(contentsOf: url) {
                            entries.append(ZipArchiveEntry(name: "custom_samples/\(url.lastPathComponent)", data: sampleData))
                        }
                    }
                }

                let zipData = ZipArchive.createArchive(entries: entries)
                try zipData.write(to: destinationURL, options: .atomic)
                return entries.count
            }
        }.value
    }

    func importBackup(from sourceURL: URL) async -> Result<Int, Error> {
        let rootDir = self.rootDirectory
        let repo = self.trackRepository
        return await Task.detached(priority: .userInitiated) {
            Result {
                let isScoped = sourceURL.startAccessingSecurityScopedResource()
                defer {
                    if isScoped { sourceURL.stopAccessingSecurityScopedResource() }
                }

                let archiveData = try Data(contentsOf: sourceURL)
                let entries = try ZipArchive.extractEntries(from: archiveData)

                let recDir = rootDir.appendingPathComponent("recordings", isDirectory: true)
                let customPacksDir = rootDir.appendingPathComponent("custom_packs", isDirectory: true)
                let customSamplesDir = rootDir.appendingPathComponent("custom_samples", isDirectory: true)
                try FileManager.default.createDirectory(at: recDir, withIntermediateDirectories: true)
                try FileManager.default.createDirectory(at: customPacksDir, withIntermediateDirectories: true)
                try FileManager.default.createDirectory(at: customSamplesDir, withIntermediateDirectories: true)

                var restoredCount = 0
                var metadataData: Data?

                for entry in entries {
                    let fileName = URL(fileURLWithPath: entry.name).lastPathComponent
                    guard !fileName.isEmpty, !entry.name.contains("..") else { continue }

                    if entry.name == "tracks_metadata.json" {
                        metadataData = entry.data
                    } else if entry.name.hasPrefix("recordings/") {
                        try entry.data.write(to: recDir.appendingPathComponent(fileName), options: .atomic)
                        restoredCount += 1
                    } else if entry.name.hasPrefix("custom_packs/") {
                        try entry.data.write(to: customPacksDir.appendingPathComponent(fileName), options: .atomic)
                        restoredCount += 1
                    } else if entry.name.hasPrefix("custom_samples/") {
                        try entry.data.write(to: customSamplesDir.appendingPathComponent(fileName), options: .atomic)
                        restoredCount += 1
                    }
                }

                if let metadataData,
                   let importedTracks = try? JSONDecoder().decode([TrackItem].self, from: metadataData) {
                    repo.importTracks(importedTracks)
                    restoredCount += importedTracks.count
                }
                return restoredCount
            }
        }.value
    }
}
