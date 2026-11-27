import Foundation
import Combine

final class TrackRepository: ObservableObject {
    static let shared = TrackRepository()

    @Published private(set) var tracks: [TrackItem] = []

    private let rootDirectory: URL
    private let recordingsDir: URL
    private let indexFile: URL

    init(rootDirectory: URL? = nil) {
        let base = rootDirectory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.rootDirectory = base
        self.recordingsDir = base.appendingPathComponent("recordings", isDirectory: true)
        self.indexFile = base.appendingPathComponent("tracks_metadata.json")
        try? FileManager.default.createDirectory(at: recordingsDir, withIntermediateDirectories: true)
        loadTracks()
    }

    var recordingsDirectory: URL {
        recordingsDir
    }

    func loadTracks() {
        guard let data = try? Data(contentsOf: indexFile),
              let decoded = try? JSONDecoder().decode([TrackItem].self, from: data) else {
            DispatchQueue.main.async {
                self.tracks = []
            }
            return
        }

        let reanchored = decoded.map { item -> TrackItem in
            var copy = item
            if !FileManager.default.fileExists(atPath: copy.filePath) {
                let name = URL(fileURLWithPath: copy.filePath).lastPathComponent
                copy.filePath = recordingsDir.appendingPathComponent(name).path
            }
            return copy
        }.sorted { $0.createdAt > $1.createdAt }

        DispatchQueue.main.async {
            self.tracks = reanchored
        }
    }

    @discardableResult
    func insertTrack(
        name: String,
        packId: String,
        durationMs: Int64,
        fileURL: URL,
        eventsJson: String
    ) -> TrackItem {
        let nextId = Int64(Date().timeIntervalSince1970 * 1000)
        let track = TrackItem(
            id: nextId,
            name: name,
            packId: packId,
            createdAt: nextId,
            durationMs: max(1000, durationMs),
            filePath: fileURL.path,
            eventsJson: eventsJson
        )
        var current = readCurrentSynchronously()
        current.insert(track, at: 0)
        persist(current)
        return track
    }

    func renameTrack(id: Int64, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var current = readCurrentSynchronously()
        if let idx = current.firstIndex(where: { $0.id == id }) {
            current[idx].name = trimmed
            persist(current)
        }
    }

    func deleteTrack(_ track: TrackItem) {
        let fileURL = resolvedFileURL(for: track)
        try? FileManager.default.removeItem(at: fileURL)
        var current = readCurrentSynchronously()
        current.removeAll { $0.id == track.id }
        persist(current)
    }

    func importTracks(_ imported: [TrackItem]) {
        var current = readCurrentSynchronously()
        for var item in imported {
            let fileName = URL(fileURLWithPath: item.filePath).lastPathComponent
            item.filePath = recordingsDir.appendingPathComponent(fileName).path
            if let existingIdx = current.firstIndex(where: { $0.id == item.id }) {
                current[existingIdx] = item
            } else {
                current.append(item)
            }
        }
        current.sort { $0.createdAt > $1.createdAt }
        persist(current)
    }

    func allTracksSnapshot() -> [TrackItem] {
        readCurrentSynchronously()
    }

    func resolvedFileURL(for track: TrackItem) -> URL {
        let direct = URL(fileURLWithPath: track.filePath)
        if FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        return recordingsDir.appendingPathComponent(direct.lastPathComponent)
    }

    private func readCurrentSynchronously() -> [TrackItem] {
        guard let data = try? Data(contentsOf: indexFile),
              let decoded = try? JSONDecoder().decode([TrackItem].self, from: data) else {
            return []
        }
        return decoded
    }

    private func persist(_ items: [TrackItem]) {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: indexFile, options: .atomic)
        }
        DispatchQueue.main.async {
            self.tracks = items
        }
    }
}
