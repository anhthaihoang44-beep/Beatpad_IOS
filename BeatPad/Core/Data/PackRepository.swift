import Foundation

protocol PackRepositoryProtocol {
    func getPack(packId: String) -> SoundPack?
    func getAllPacks() -> [SoundPack]
}

final class AssetPackRepository: PackRepositoryProtocol {
    static let packOrder = [
        "trap",
        "cyber_edm",
        "deep_house",
        "cyber_dubstep",
        "future_bass",
        "lofi_chill",
        "neuro_dnb",
        "retro_electro"
    ]

    private let bundle: Bundle
    private let customPackManager: CustomPackManager

    init(bundle: Bundle = .main, customPackManager: CustomPackManager = CustomPackManager()) {
        self.bundle = bundle
        self.customPackManager = customPackManager
    }

    func getPack(packId: String) -> SoundPack? {
        if packId == CustomPackManager.customPackId || packId == "my_pads" {
            return customPackManager.loadCustomPack()
        }

        let candidates = [
            "packs/\(packId)/pack.json",
            "packs/\(packId).json"
        ]
        for relativePath in candidates {
            if let url = AssetLocator.url(for: relativePath, bundle: bundle),
               let data = try? Data(contentsOf: url),
               let manifest = try? JSONDecoder().decode(PackManifest.self, from: data) {
                return Self.mapManifestToDomain(manifest)
            }
        }
        return nil
    }

    func getAllPacks() -> [SoundPack] {
        var packs = Self.packOrder.compactMap { getPack(packId: $0) }
        packs.append(customPackManager.loadCustomPack())
        return packs
    }

    static func mapManifestToDomain(_ manifest: PackManifest) -> SoundPack {
        let pads = manifest.pads.map { p -> PadInfo in
            let family = p.family ?? .drums
            let colorHex = (p.color?.isEmpty == false) ? p.color! : family.hexColor
            return PadInfo(
                index: p.actualIndex,
                name: p.name,
                family: family,
                fileA: p.resolveFileA(packId: manifest.id),
                fileB: p.resolveFileB(packId: manifest.id),
                colorHex: colorHex,
                mode: p.mode ?? .oneShot
            )
        }

        let demo: String
        if let demoSample = manifest.demoSample, !demoSample.isEmpty {
            demo = demoSample
        } else {
            demo = pads.first(where: { !$0.fileA.isEmpty })?.fileA ?? ""
        }

        return SoundPack(
            id: manifest.id,
            name: manifest.name,
            genre: manifest.genre,
            bpm: manifest.bpm,
            key: manifest.key,
            producer: manifest.producer ?? "BeatPad Studio",
            isNew: manifest.isNew ?? false,
            colorPrimary: manifest.colorPrimary ?? "#FFC83D",
            colorSecondary: manifest.colorSecondary ?? "#FF8A3D",
            demoSample: demo,
            pads: pads
        )
    }
}
