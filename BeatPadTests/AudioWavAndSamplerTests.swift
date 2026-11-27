import XCTest
import AVFoundation
@testable import BeatPad

final class AudioWavAndSamplerTests: XCTestCase {
    func testAudioGraphConnectsAllPadAndOneShotVoices() {
        let engine = AVAudioEngine()
        let padMixer = AVAudioMixerNode()
        let varispeed = AVAudioUnitVarispeed()
        let metroHigh = AVAudioPlayerNode()
        let metroLow = AVAudioPlayerNode()
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(AppConfig.sampleRate),
            channels: 2,
            interleaved: false
        )!

        let nodes = PCMBufferDecoder.configureAudioGraph(
            engine: engine,
            padMixer: padMixer,
            varispeed: varispeed,
            format: format,
            oneShotPoolSize: 16,
            metroHigh: metroHigh,
            metroLow: metroLow
        )

        XCTAssertEqual(nodes.loops.count, AppConfig.numPads)
        XCTAssertEqual(nodes.oneShots.count, 16)
        for (_, player) in nodes.loops {
            XCTAssertFalse(engine.outputConnectionPoints(for: player, outputBus: 0).isEmpty)
        }
        for voice in nodes.oneShots {
            XCTAssertFalse(engine.outputConnectionPoints(for: voice, outputBus: 0).isEmpty)
        }
        XCTAssertFalse(engine.outputConnectionPoints(for: padMixer, outputBus: 0).isEmpty)
        XCTAssertFalse(engine.outputConnectionPoints(for: varispeed, outputBus: 0).isEmpty)
        XCTAssertFalse(engine.outputConnectionPoints(for: metroHigh, outputBus: 0).isEmpty)
        XCTAssertFalse(engine.outputConnectionPoints(for: metroLow, outputBus: 0).isEmpty)
    }

    func testDefaultLanguageIsEnglish() {
        let suiteName = "test.beatpad.prefs.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = UserPreferencesRepository(defaults: defaults)
        XCTAssertEqual(prefs.appLanguage, "en")
        XCTAssertEqual(L10n.string("play", language: prefs.appLanguage), "Play")
    }

    func testAudioEnginePreloadAndTriggerAllPadsDoesNotCrash() async {
        guard let pack = AssetPackRepository().getPack(packId: "trap") else {
            XCTFail("Expected trap pack to exist in app bundle")
            return
        }
        let engine = AudioEngine()
        defer { engine.releaseEngine() }
        let ok = await engine.preload(pack: pack)
        XCTAssertTrue(ok)
        engine.setQuantizeEnabled(false)
        for pad in pack.pads {
            engine.onPadDown(index: pad.index)
        }
        engine.playMetronomeTick(isAccent: true)
    }

    func testTimelineMixLengthCalculation() {
        let durations: [String: Int64] = [
            "0_SIDE_A": 500,
            "1_SIDE_A": 800,
            "4_SIDE_A": 1500
        ]

        XCTAssertEqual(
            AudioRenderer.calculateMixDurationMs(events: [], sampleDurationsMs: durations, recordingDurationMs: 2000),
            2000
        )

        let events = [
            RecordingEvent(padIndex: 0, pressTimeMs: 0, side: "SIDE_A"),
            RecordingEvent(padIndex: 1, pressTimeMs: 1000, side: "SIDE_A")
        ]
        XCTAssertEqual(
            AudioRenderer.calculateMixDurationMs(events: events, sampleDurationsMs: durations, recordingDurationMs: 1500, tailMs: 500),
            2300
        )

        let loopEvents = [
            RecordingEvent(padIndex: 4, pressTimeMs: 500, releaseTimeMs: 3000, side: "SIDE_A")
        ]
        XCTAssertEqual(
            AudioRenderer.calculateMixDurationMs(events: loopEvents, sampleDurationsMs: durations, recordingDurationMs: 3200, tailMs: 500),
            3700
        )
    }

    func testWavWriteAndDecodeRoundTrip() throws {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("test_mix_\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let frameCount = 4410
        let left = (0..<frameCount).map { Float(sin(Double($0) * 0.1) * 0.8) }
        let right = (0..<frameCount).map { Float(sin(Double($0) * 0.1 + 0.5) * 0.8) }

        try AudioRenderer.writeWavFile(destinationURL: tempURL, masterL: left, masterR: right, frameCount: frameCount)
        let data = try Data(contentsOf: tempURL)
        XCTAssertEqual(data.count, 44 + frameCount * 4)

        let decoded = AudioRenderer.decodeWavData(data)
        XCTAssertEqual(decoded.frameCount, frameCount)
        XCTAssertEqual(decoded.durationMs, 100)
        let peak = decoded.frames.map { abs($0) }.max() ?? 0
        XCTAssertTrue(peak >= 0.75 && peak <= 0.85)
    }

    func testWaveformDownsampling() {
        let pcm: [Int16] = (0..<44_100).map { i in
            let t = Double(i) / 44_100.0
            return Int16(sin(2.0 * Double.pi * 440.0 * t) * 20_000.0)
        }
        let bars = WaveformUtil.downsamplePCM(pcm, barCount: 40)
        XCTAssertEqual(bars.count, 40)
        XCTAssertTrue(bars.allSatisfy { $0 >= 0.08 && $0 <= 1.0 })
    }

    func testSamplerTrimNormalizeSliceAndWavHeader() throws {
        let trimmed = AudioRecordSampler.trimSilence([0.001, 0.005, 0.5, 0.8, -0.6, 0.002], threshold: 0.02)
        XCTAssertEqual(trimmed.count, 3)

        let normalized = AudioRecordSampler.normalizeAudio([0.1, -0.2, 0.15, -0.05])
        let maxPeak = normalized.map { abs($0) }.max() ?? 0
        XCTAssertEqual(maxPeak, 0.95, accuracy: 0.001)

        let samples = (0..<1000).map { Float($0) }
        let sliced = AudioRecordSampler.sliceAudio(samples, startFraction: 0.2, endFraction: 0.6)
        XCTAssertEqual(sliced.count, 400)
        XCTAssertEqual(sliced.first ?? -1, 200.0, accuracy: 0.001)
        XCTAssertEqual(sliced.last ?? -1, 599.0, accuracy: 0.001)

        let wavURL = FileManager.default.temporaryDirectory.appendingPathComponent("test_sample_\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: wavURL) }
        try AudioRecordSampler.saveToWavFile(samples: [0.0, 0.5, -0.5, 0.25, -0.25], destinationURL: wavURL)
        let bytes = try Data(contentsOf: wavURL)
        XCTAssertEqual(bytes.count, 54)
        XCTAssertEqual(String(data: bytes.subdata(in: 0..<4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: bytes.subdata(in: 8..<12), encoding: .ascii), "WAVE")
        XCTAssertEqual(String(data: bytes.subdata(in: 12..<16), encoding: .ascii), "fmt ")
        XCTAssertEqual(String(data: bytes.subdata(in: 36..<40), encoding: .ascii), "data")
    }
}
