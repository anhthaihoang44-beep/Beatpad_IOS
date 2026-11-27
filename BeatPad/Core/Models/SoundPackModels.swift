import SwiftUI

enum InstrumentFamily: String, Codable, CaseIterable, Identifiable {
    case drums = "DRUMS"
    case bass = "BASS"
    case synth = "SYNTH"
    case chords = "CHORDS"
    case fxVocal = "FX_VOCAL"
    case fx = "FX"
    case vocal = "VOCAL"

    var id: String { rawValue }

    static var selectableCases: [InstrumentFamily] {
        [.drums, .bass, .synth, .chords, .vocal]
    }

    var color: Color {
        switch self {
        case .drums: return AppTheme.familyDrums
        case .bass: return AppTheme.familyBass
        case .synth: return AppTheme.familySynth
        case .chords: return AppTheme.familyChords
        case .fxVocal, .fx, .vocal: return AppTheme.familyFxVocal
        }
    }

    var hexColor: String {
        switch self {
        case .drums: return "#FF8A3D"
        case .bass: return "#FF4D8D"
        case .synth: return "#5CE05C"
        case .chords: return "#3DA5FF"
        case .fxVocal, .fx, .vocal: return "#FFD83D"
        }
    }
}

enum PadMode: String, Codable {
    case oneShot = "ONE_SHOT"
    case loop = "LOOP"
}

enum PackSide: String, Codable {
    case sideA = "SIDE_A"
    case sideB = "SIDE_B"

    var label: String {
        self == .sideA ? "A" : "B"
    }

    func toggled() -> PackSide {
        self == .sideA ? .sideB : .sideA
    }
}

struct PadInfo: Identifiable, Equatable {
    let index: Int
    let name: String
    let family: InstrumentFamily
    let fileA: String
    let fileB: String
    let colorHex: String
    let mode: PadMode

    var id: Int { index }
    var color: Color { Color(hex: colorHex) }

    func currentFile(for side: PackSide) -> String {
        side == .sideA ? fileA : fileB
    }
}

struct PadManifest: Codable {
    let index: Int?
    let id: Int?
    let name: String
    let family: InstrumentFamily?
    let file: String?
    let samplePath: String?
    let fileB: String?
    let color: String?
    let mode: PadMode?
    let loopBars: Int?

    var actualIndex: Int {
        id ?? index ?? 0
    }

    func resolveFileA(packId: String) -> String {
        if let samplePath, !samplePath.isEmpty { return samplePath }
        if let file, !file.isEmpty {
            if file.hasPrefix("samples/") || file.hasPrefix("packs/") {
                return file
            }
            return "packs/\(packId)/\(file)"
        }
        return "packs/\(packId)/pad_\(actualIndex).wav"
    }

    func resolveFileB(packId: String) -> String {
        if let fileB, !fileB.isEmpty {
            if fileB.hasPrefix("samples/") || fileB.hasPrefix("packs/") {
                return fileB
            }
            return "packs/\(packId)/\(fileB)"
        }
        return resolveFileA(packId: packId)
    }
}

struct PackManifest: Codable {
    let id: String
    let name: String
    let genre: String
    let bpm: Int
    let key: String
    let producer: String?
    let isNew: Bool?
    let colorPrimary: String?
    let colorSecondary: String?
    let demoSample: String?
    let pads: [PadManifest]
}

struct SoundPack: Identifiable, Equatable {
    let id: String
    let name: String
    let genre: String
    let bpm: Int
    let key: String
    let producer: String
    let isNew: Bool
    let colorPrimary: String
    let colorSecondary: String
    let demoSample: String
    let pads: [PadInfo]
}
