import SwiftUI

enum AppConfig {
    static let appName = "BeatPad"
    static let appVersion = "1.0.0"
    static let sampleRate = 44_100
    static let numPads = 12
    static let gridColumns = 3
    static let gridRows = 4
}

enum AppTheme {
    static let backgroundDark = Color(hex: "#15171C")
    static let surfaceDark = Color(hex: "#1E2129")
    static let surfaceElevatedDark = Color(hex: "#282C37")
    static let controlTileDark = Color(hex: "#262A34")
    static let borderDark = Color(hex: "#333846")

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: "#9EA6B8")

    static let amberAccent = Color(hex: "#FFC83D")
    static let padActiveOutline = Color.white
    static let padRecordingRed = Color(hex: "#FF3B30")
    static let perfectMint = Color(hex: "#00F5D4")
    static let missPink = Color(hex: "#FF3366")

    static let familyDrums = Color(hex: "#FF8A3D")
    static let familyBass = Color(hex: "#FF4D8D")
    static let familySynth = Color(hex: "#5CE05C")
    static let familyChords = Color(hex: "#3DA5FF")
    static let familyFxVocal = Color(hex: "#FFD83D")
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
        case 8:
            (a, r, g, b) = ((value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
        default:
            (a, r, g, b) = (255, 255, 138, 61)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}
