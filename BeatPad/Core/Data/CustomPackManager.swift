import Foundation

final class CustomPackManager {
    static let customPackId = "custom_my_pads"

    private let rootDirectory: URL
    private let packDir: URL
    private let samplesDir: URL
    private let packFile: URL

    private struct StoredCustomPack: Codable {
        let id: String
        let name: String
        let genre: String
        let bpm: Int
        let pads: [StoredCustomPad]
    }

    private struct StoredCustomPad: Codable {
        let id: Int
        let name: String
        let family: String
        let fileA: String
        let fileB: String
        let color: String
    }

    init(rootDirectory: URL? = nil) {
        let base = rootDirectory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.rootDirectory = base
        self.packDir = base.appendingPathComponent("custom_packs", isDirectory: true)
        self.samplesDir = base.appendingPathComponent("custom_samples", isDirectory: true)
        self.packFile = packDir.appendingPathComponent("my_pads.json")
        try? FileManager.default.createDirectory(at: packDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: samplesDir, withIntermediateDirectories: true)
    }

    func loadCustomPack() -> SoundPack {
        if !FileManager.default.fileExists(atPath: packFile.path) {
            return createDefaultCustomPack()
        }
        guard let data = try? Data(contentsOf: packFile),
              let decoded = try? JSONDecoder().decode(StoredCustomPack.self, from: data) else {
            return createDefaultCustomPack()
        }

        let pads = decoded.pads.map { stored in
            let family = InstrumentFamily(rawValue: stored.family) ?? .drums
            let resolvedA = resolveCustomSamplePath(stored.fileA)
            let resolvedB = resolveCustomSamplePath(stored.fileB.isEmpty ? stored.fileA : stored.fileB)
            return PadInfo(
                index: stored.id,
                name: stored.name,
                family: family,
                fileA: resolvedA,
                fileB: resolvedB,
                colorHex: stored.color.isEmpty ? family.hexColor : stored.color,
                mode: .oneShot
            )
        }

        return SoundPack(
            id: Self.customPackId,
            name: decoded.name.isEmpty ? "My Pads" : decoded.name,
            genre: "Custom",
            bpm: decoded.bpm > 0 ? decoded.bpm : 130,
            key: "C Major",
            producer: "BeatPad Studio",
            isNew: false,
            colorPrimary: "#FFC83D",
            colorSecondary: "#5CE05C",
            demoSample: pads.first(where: { !$0.fileA.isEmpty })?.fileA ?? "",
            pads: pads
        )
    }

    @discardableResult
    func assignSampleToPad(
        padIndex: Int,
        sampleFileURL: URL,
        padName: String,
        family: InstrumentFamily
    ) throws -> SoundPack {
        try FileManager.default.createDirectory(at: samplesDir, withIntermediateDirectories: true)
        let currentPack = loadCustomPack()
        let destURL = samplesDir.appendingPathComponent("pad_\(padIndex).wav")
        if FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.copyItem(at: sampleFileURL, to: destURL)

        let updatedPads = currentPack.pads.map { pad -> PadInfo in
            guard pad.index == padIndex else { return pad }
            let trimmedName = padName.trimmingCharacters(in: .whitespacesAndNewlines)
            return PadInfo(
                index: pad.index,
                name: trimmedName.isEmpty ? "Pad \(padIndex + 1)" : trimmedName,
                family: family,
                fileA: destURL.path,
                fileB: destURL.path,
                colorHex: family.hexColor,
                mode: .oneShot
            )
        }

        let updatedPack = SoundPack(
            id: currentPack.id,
            name: currentPack.name,
            genre: currentPack.genre,
            bpm: currentPack.bpm,
            key: currentPack.key,
            producer: currentPack.producer,
            isNew: currentPack.isNew,
            colorPrimary: currentPack.colorPrimary,
            colorSecondary: currentPack.colorSecondary,
            demoSample: updatedPads.first(where: { !$0.fileA.isEmpty })?.fileA ?? "",
            pads: updatedPads
        )
        saveCustomPack(updatedPack)
        return updatedPack
    }

    private func createDefaultCustomPack() -> SoundPack {
        let families: [InstrumentFamily] = [.drums, .bass, .synth, .chords, .vocal]
        let defaultPads = (0..<AppConfig.numPads).map { i in
            let family = families[i % families.count]
            return PadInfo(
                index: i,
                name: "Mic Pad \(i + 1)",
                family: family,
                fileA: "",
                fileB: "",
                colorHex: family.hexColor,
                mode: .oneShot
            )
        }
        let pack = SoundPack(
            id: Self.customPackId,
            name: "My Pads",
            genre: "Custom",
            bpm: 130,
            key: "C Major",
            producer: "BeatPad Studio",
            isNew: false,
            colorPrimary: "#FFC83D",
            colorSecondary: "#5CE05C",
            demoSample: "",
            pads: defaultPads
        )
        saveCustomPack(pack)
        return pack
    }

    private func saveCustomPack(_ pack: SoundPack) {
        let storedPads = pack.pads.map { pad in
            let relA = pad.fileA.isEmpty ? "" : URL(fileURLWithPath: pad.fileA).lastPathComponent
            let relB = pad.fileB.isEmpty ? "" : URL(fileURLWithPath: pad.fileB).lastPathComponent
            return StoredCustomPad(
                id: pad.index,
                name: pad.name,
                family: pad.family.rawValue,
                fileA: relA.isEmpty ? "" : samplesDir.appendingPathComponent(relA).path,
                fileB: relB.isEmpty ? "" : samplesDir.appendingPathComponent(relB).path,
                color: pad.colorHex
            )
        }
        let payload = StoredCustomPack(
            id: pack.id,
            name: pack.name,
            genre: pack.genre,
            bpm: pack.bpm,
            pads: storedPads
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: packFile, options: .atomic)
        }
    }

    private func resolveCustomSamplePath(_ storedPath: String) -> String {
        guard !storedPath.isEmpty else { return "" }
        if FileManager.default.fileExists(atPath: storedPath) {
            return storedPath
        }
        let fileName = URL(fileURLWithPath: storedPath).lastPathComponent
        let candidate = samplesDir.appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate.path : ""
    }
}
