import Foundation
import Compression

struct ZipArchiveEntry: Equatable {
    let name: String
    let data: Data
}

enum ZipArchiveError: LocalizedError {
    case invalidArchive
    case unsupportedCompression(UInt16)
    case decompressionFailed

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "Invalid or corrupted ZIP archive."
        case .unsupportedCompression(let method): return "Unsupported ZIP compression method \(method)."
        case .decompressionFailed: return "Failed to decompress ZIP entry."
        }
    }
}

/// Zero-dependency PKZIP reader/writer compatible with Android ZipOutputStream / ZipInputStream.
enum ZipArchive {
    private static let localHeaderSig: UInt32 = 0x0403_4B50
    private static let centralHeaderSig: UInt32 = 0x0201_4B50
    private static let eocdSig: UInt32 = 0x0605_4B50

    private struct CentralRecord {
        let nameData: Data
        let crc: UInt32
        let size: UInt32
        let localOffset: UInt32
    }

    static func createArchive(entries: [ZipArchiveEntry]) -> Data {
        var archive = Data()
        var records: [CentralRecord] = []

        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)
            let localOffset = UInt32(archive.count)

            archive.appendLittleEndian(localHeaderSig)
            archive.appendLittleEndian(UInt16(20))      // version needed
            archive.appendLittleEndian(UInt16(0x0800))  // UTF-8 filename flag
            archive.appendLittleEndian(UInt16(0))       // compression: STORED
            archive.appendLittleEndian(UInt16(0))       // mod time
            archive.appendLittleEndian(UInt16(0x5421))  // mod date
            archive.appendLittleEndian(crc)
            archive.appendLittleEndian(size)
            archive.appendLittleEndian(size)
            archive.appendLittleEndian(UInt16(nameData.count))
            archive.appendLittleEndian(UInt16(0))       // extra length
            archive.append(nameData)
            archive.append(entry.data)

            records.append(CentralRecord(nameData: nameData, crc: crc, size: size, localOffset: localOffset))
        }

        let cdOffset = UInt32(archive.count)
        for rec in records {
            archive.appendLittleEndian(centralHeaderSig)
            archive.appendLittleEndian(UInt16(20))      // version made by
            archive.appendLittleEndian(UInt16(20))      // version needed
            archive.appendLittleEndian(UInt16(0x0800))  // UTF-8 filename flag
            archive.appendLittleEndian(UInt16(0))       // STORED
            archive.appendLittleEndian(UInt16(0))
            archive.appendLittleEndian(UInt16(0x5421))
            archive.appendLittleEndian(rec.crc)
            archive.appendLittleEndian(rec.size)
            archive.appendLittleEndian(rec.size)
            archive.appendLittleEndian(UInt16(rec.nameData.count))
            archive.appendLittleEndian(UInt16(0))       // extra
            archive.appendLittleEndian(UInt16(0))       // comment
            archive.appendLittleEndian(UInt16(0))       // disk start
            archive.appendLittleEndian(UInt16(0))       // internal attrs
            archive.appendLittleEndian(UInt32(0))       // external attrs
            archive.appendLittleEndian(rec.localOffset)
            archive.append(rec.nameData)
        }

        let cdSize = UInt32(archive.count) - cdOffset
        let entryCount = UInt16(records.count)
        archive.appendLittleEndian(eocdSig)
        archive.appendLittleEndian(UInt16(0))
        archive.appendLittleEndian(UInt16(0))
        archive.appendLittleEndian(entryCount)
        archive.appendLittleEndian(entryCount)
        archive.appendLittleEndian(cdSize)
        archive.appendLittleEndian(cdOffset)
        archive.appendLittleEndian(UInt16(0))
        return archive
    }

    static func extractEntries(from data: Data) throws -> [ZipArchiveEntry] {
        guard data.count >= 22 else { throw ZipArchiveError.invalidArchive }
        let searchStart = max(0, data.count - 65_557)
        var eocdOffset: Int?
        var idx = data.count - 22
        while idx >= searchStart {
            if data.readUInt32LE(at: idx) == eocdSig {
                eocdOffset = idx
                break
            }
            if idx == 0 { break }
            idx -= 1
        }
        guard let eocd = eocdOffset else { throw ZipArchiveError.invalidArchive }

        let totalEntries = Int(data.readUInt16LE(at: eocd + 10))
        var cursor = Int(data.readUInt32LE(at: eocd + 16))
        var entries: [ZipArchiveEntry] = []

        for _ in 0..<totalEntries {
            guard cursor + 46 <= data.count, data.readUInt32LE(at: cursor) == centralHeaderSig else {
                throw ZipArchiveError.invalidArchive
            }
            let method = data.readUInt16LE(at: cursor + 10)
            let compressedSize = Int(data.readUInt32LE(at: cursor + 20))
            let uncompressedSize = Int(data.readUInt32LE(at: cursor + 24))
            let nameLen = Int(data.readUInt16LE(at: cursor + 28))
            let extraLen = Int(data.readUInt16LE(at: cursor + 30))
            let commentLen = Int(data.readUInt16LE(at: cursor + 32))
            let localOffset = Int(data.readUInt32LE(at: cursor + 42))

            guard cursor + 46 + nameLen <= data.count else { throw ZipArchiveError.invalidArchive }
            let nameData = data.subdata(in: (cursor + 46)..<(cursor + 46 + nameLen))
            let name = String(data: nameData, encoding: .utf8) ?? ""
            cursor += 46 + nameLen + extraLen + commentLen

            guard !name.hasSuffix("/") else { continue }
            guard localOffset + 30 <= data.count, data.readUInt32LE(at: localOffset) == localHeaderSig else {
                throw ZipArchiveError.invalidArchive
            }
            let lhNameLen = Int(data.readUInt16LE(at: localOffset + 26))
            let lhExtraLen = Int(data.readUInt16LE(at: localOffset + 28))
            let payloadStart = localOffset + 30 + lhNameLen + lhExtraLen
            let payloadEnd = payloadStart + compressedSize
            guard payloadEnd <= data.count else { throw ZipArchiveError.invalidArchive }

            let compressedPayload = data.subdata(in: payloadStart..<payloadEnd)
            let outputData: Data
            switch method {
            case 0:
                outputData = compressedPayload
            case 8:
                outputData = try decompressDeflate(compressedPayload, expectedSize: uncompressedSize)
            default:
                throw ZipArchiveError.unsupportedCompression(method)
            }
            entries.append(ZipArchiveEntry(name: name, data: outputData))
        }
        return entries
    }

    private static func decompressDeflate(_ compressed: Data, expectedSize: Int) throws -> Data {
        if compressed.isEmpty { return Data() }
        let destCapacity = max(expectedSize, compressed.count * 4, 1024)
        var destination = [UInt8](repeating: 0, count: destCapacity)
        let decodedSize = compressed.withUnsafeBytes { rawSrc -> Int in
            guard let srcPtr = rawSrc.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(
                &destination,
                destCapacity,
                srcPtr,
                compressed.count,
                nil,
                COMPRESSION_ZLIB
            )
        }
        guard decodedSize > 0 else { throw ZipArchiveError.decompressionFailed }
        return Data(destination.prefix(decodedSize))
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                let mask = (crc & 1) == 1 ? UInt32(0xEDB8_8320) : 0
                crc = (crc >> 1) ^ mask
            }
        }
        return ~crc
    }
}
