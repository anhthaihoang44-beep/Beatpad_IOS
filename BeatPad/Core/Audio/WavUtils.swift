import Foundation

enum AssetLocator {
    /// Resolves either an absolute file path on disk or a relative bundle path like `samples/trap/pad_0.wav` or `packs/trap/pack.json`.
    static func url(for path: String, bundle: Bundle = .main) -> URL? {
        guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        if path.hasPrefix("/") {
            let fileURL = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                return fileURL
            }
        }

        if let resourceURL = bundle.resourceURL {
            let direct = resourceURL.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }

        let nsPath = path as NSString
        let ext = nsPath.pathExtension
        let name = (nsPath.lastPathComponent as NSString).deletingPathExtension
        let directory = nsPath.deletingLastPathComponent
        if !directory.isEmpty,
           let url = bundle.url(forResource: name, withExtension: ext, subdirectory: directory) {
            return url
        }
        return bundle.url(forResource: name, withExtension: ext)
    }
}

enum WavUtils {
    /// Builds a standard 44-byte RIFF/WAVE PCM header.
    static func makeWavHeader(
        audioByteLength: UInt32,
        sampleRate: UInt32 = UInt32(AppConfig.sampleRate),
        channels: UInt16 = 1,
        bitsPerSample: UInt16 = 16
    ) -> Data {
        let totalDataLen = audioByteLength + 36
        let blockAlign = channels * (bitsPerSample / 8)
        let byteRate = sampleRate * UInt32(blockAlign)

        var data = Data(capacity: 44)
        data.append(contentsOf: "RIFF".utf8)
        data.appendLittleEndian(totalDataLen)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.appendLittleEndian(UInt32(16))
        data.appendLittleEndian(UInt16(1))
        data.appendLittleEndian(channels)
        data.appendLittleEndian(sampleRate)
        data.appendLittleEndian(byteRate)
        data.appendLittleEndian(blockAlign)
        data.appendLittleEndian(bitsPerSample)
        data.append(contentsOf: "data".utf8)
        data.appendLittleEndian(audioByteLength)
        return data
    }
}

extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }

    func readUInt16LE(at offset: Int) -> UInt16 {
        guard offset >= 0, offset + 2 <= count else { return 0 }
        return UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readInt16LE(at offset: Int) -> Int16 {
        Int16(bitPattern: readUInt16LE(at: offset))
    }

    func readUInt32LE(at offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= count else { return 0 }
        return UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
    }
}
