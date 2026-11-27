import Foundation

enum AudioRenderer {
    static let sampleRate = AppConfig.sampleRate
    static let channels = 2
    static let bitsPerSample = 16

    struct DecodedSample {
        let frames: [Float] // Interleaved L, R in -1.0...1.0
        let frameCount: Int
        let durationMs: Int64
    }

    static func calculateMixDurationMs(
        events: [RecordingEvent],
        sampleDurationsMs: [String: Int64],
        recordingDurationMs: Int64 = 0,
        tailMs: Int64 = 500
    ) -> Int64 {
        guard !events.isEmpty else {
            return max(recordingDurationMs, 1000)
        }

        var maxEndMs = recordingDurationMs
        for event in events {
            let key = "\(event.padIndex)_\(event.side)"
            let sampleDuration = sampleDurationsMs[key] ?? 1000
            let eventEnd: Int64
            if event.releaseTimeMs > event.pressTimeMs {
                eventEnd = max(event.pressTimeMs + sampleDuration, event.releaseTimeMs + 200)
            } else {
                eventEnd = event.pressTimeMs + sampleDuration
            }
            if eventEnd > maxEndMs {
                maxEndMs = eventEnd
            }
        }
        return maxEndMs + tailMs
    }

    static func renderMixToWav(
        pack: SoundPack,
        events: [RecordingEvent],
        destinationURL: URL,
        recordingDurationMs: Int64 = 0,
        onProgress: @escaping @Sendable (Float) -> Void = { _ in }
    ) async -> Result<URL, Error> {
        await Task.detached(priority: .userInitiated) {
            Result {
                onProgress(0.05)

                var sampleCache: [String: DecodedSample] = [:]
                let padMap = Dictionary(uniqueKeysWithValues: pack.pads.map { ($0.index, $0) })
                let neededKeys = Set(events.map { "\($0.padIndex)_\($0.side)" })
                let totalKeys = max(1, neededKeys.count)
                var loadedKeys = 0

                for key in neededKeys {
                    let parts = key.split(separator: "_")
                    guard let first = parts.first, let padIndex = Int(first), let pad = padMap[padIndex] else {
                        loadedKeys += 1
                        continue
                    }
                    let side = parts.dropFirst().joined(separator: "_")
                    let path = (side == PackSide.sideB.rawValue && !pad.fileB.isEmpty) ? pad.fileB : pad.fileA
                    if let url = AssetLocator.url(for: path), let data = try? Data(contentsOf: url) {
                        sampleCache[key] = decodeWavData(data)
                    }
                    loadedKeys += 1
                    onProgress(0.05 + (Float(loadedKeys) / Float(totalKeys)) * 0.25)
                }

                let sampleDurations = sampleCache.mapValues { $0.durationMs }
                let mixDurationMs = calculateMixDurationMs(
                    events: events,
                    sampleDurationsMs: sampleDurations,
                    recordingDurationMs: recordingDurationMs
                )
                let totalFrames = max(sampleRate, Int((mixDurationMs * Int64(sampleRate)) / 1000))
                var masterL = [Float](repeating: 0.0, count: totalFrames)
                var masterR = [Float](repeating: 0.0, count: totalFrames)

                onProgress(0.35)

                let totalEvents = max(1, events.count)
                for (idx, event) in events.enumerated() {
                    let key = "\(event.padIndex)_\(event.side)"
                    guard let sample = sampleCache[key], sample.frameCount > 0 else { continue }

                    let rawStart = Int((event.pressTimeMs * Int64(sampleRate)) / 1000)
                    let startFrame = min(totalFrames - 1, max(0, rawStart))
                    let pad = padMap[event.padIndex]
                    let isLoop = pad?.mode == .loop

                    let releaseFrame: Int
                    if isLoop && event.releaseTimeMs > event.pressTimeMs {
                        releaseFrame = min(totalFrames, max(0, Int((event.releaseTimeMs * Int64(sampleRate)) / 1000)))
                    } else {
                        releaseFrame = totalFrames
                    }

                    var currentFrame = startFrame
                    var sampleFrameIndex = 0

                    while currentFrame < totalFrames && currentFrame < releaseFrame {
                        masterL[currentFrame] += sample.frames[sampleFrameIndex * 2]
                        masterR[currentFrame] += sample.frames[sampleFrameIndex * 2 + 1]

                        sampleFrameIndex += 1
                        if sampleFrameIndex >= sample.frameCount {
                            if isLoop && currentFrame < releaseFrame {
                                sampleFrameIndex = 0
                            } else {
                                break
                            }
                        }
                        currentFrame += 1
                    }

                    onProgress(0.35 + (Float(idx + 1) / Float(totalEvents)) * 0.40)
                }

                // Peak normalization & clipping protection
                onProgress(0.80)
                var maxPeak: Float = 0.0
                for i in 0..<totalFrames {
                    let peak = max(abs(masterL[i]), abs(masterR[i]))
                    if peak > maxPeak { maxPeak = peak }
                }

                let scale: Float = maxPeak > 0.95 ? (0.95 / maxPeak) : 1.0
                for i in 0..<totalFrames {
                    masterL[i] = min(1.0, max(-1.0, masterL[i] * scale))
                    masterR[i] = min(1.0, max(-1.0, masterR[i] * scale))
                }

                onProgress(0.90)
                try FileManager.default.createDirectory(
                    at: destinationURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try writeWavFile(
                    destinationURL: destinationURL,
                    masterL: masterL,
                    masterR: masterR,
                    frameCount: totalFrames
                )

                onProgress(1.0)
                return destinationURL
            }
        }.value
    }

    static func decodeWavData(_ data: Data) -> DecodedSample {
        guard data.count >= 44 else {
            return DecodedSample(frames: [], frameCount: 0, durationMs: 0)
        }

        let channels = Int(data.readUInt16LE(at: 22))
        let wavSampleRate = Int(data.readUInt32LE(at: 24))

        var dataOffset = 12
        var dataSize = data.count - 44
        while dataOffset + 8 <= data.count {
            let chunkID = String(data: data.subdata(in: dataOffset..<(dataOffset + 4)), encoding: .ascii) ?? ""
            let chunkSize = Int(data.readUInt32LE(at: dataOffset + 4))
            if chunkID == "data" {
                dataOffset += 8
                dataSize = min(chunkSize, data.count - dataOffset)
                break
            }
            let paddedSize = chunkSize + (chunkSize % 2)
            dataOffset += 8 + max(0, paddedSize)
        }
        if dataOffset >= data.count { dataOffset = 44 }

        let shortCount = max(0, dataSize / 2)
        let isStereo = channels == 2
        let frameCount = isStereo ? (shortCount / 2) : shortCount
        var interleaved = [Float](repeating: 0.0, count: frameCount * 2)

        if isStereo {
            for i in 0..<frameCount {
                let left = Float(data.readInt16LE(at: dataOffset + i * 4)) / 32768.0
                let right = Float(data.readInt16LE(at: dataOffset + i * 4 + 2)) / 32768.0
                interleaved[i * 2] = left
                interleaved[i * 2 + 1] = right
            }
        } else {
            for i in 0..<frameCount {
                let mono = Float(data.readInt16LE(at: dataOffset + i * 2)) / 32768.0
                interleaved[i * 2] = mono
                interleaved[i * 2 + 1] = mono
            }
        }

        let durationMs = wavSampleRate > 0 ? Int64((frameCount * 1000) / wavSampleRate) : 0
        return DecodedSample(frames: interleaved, frameCount: frameCount, durationMs: durationMs)
    }

    static func writeWavFile(
        destinationURL: URL,
        masterL: [Float],
        masterR: [Float],
        frameCount: Int
    ) throws {
        let clampedFrames = min(frameCount, min(masterL.count, masterR.count))
        let totalAudioBytes = UInt32(clampedFrames * 4)
        var output = WavUtils.makeWavHeader(
            audioByteLength: totalAudioBytes,
            sampleRate: UInt32(sampleRate),
            channels: UInt16(channels),
            bitsPerSample: UInt16(bitsPerSample)
        )
        output.reserveCapacity(44 + clampedFrames * 4)

        for i in 0..<clampedFrames {
            let shortL = Int16(min(32767, max(-32768, Int(masterL[i] * 32767.0))))
            let shortR = Int16(min(32767, max(-32768, Int(masterR[i] * 32767.0))))
            output.appendLittleEndian(shortL)
            output.appendLittleEndian(shortR)
        }

        try output.write(to: destinationURL, options: .atomic)
    }
}
