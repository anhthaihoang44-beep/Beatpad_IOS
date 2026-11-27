import Foundation
import AVFoundation

/// Records microphone input up to 3 seconds and provides silence trimming, normalization, slicing, and preview playback.
final class AudioRecordSampler: ObservableObject {
    static let sampleRate = AppConfig.sampleRate
    static let maxRecordSeconds: Double = 3.0

    @Published private(set) var isRecording = false
    @Published private(set) var elapsedMs: Int64 = 0

    private var recorder: AVAudioRecorder?
    private var previewPlayer: AVAudioPlayer?
    private var recordingURL: URL?
    private var progressTimer: Timer?
    private var startTime: Date?
    private var completionHandler: ((Result<[Float], Error>) -> Void)?

    func requestMicrophonePermission(completion: @escaping (Bool) -> Void) {
        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            completion(true)
        case .denied:
            completion(false)
        case .undetermined:
            session.requestRecordPermission { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        @unknown default:
            completion(false)
        }
    }

    func startRecording(onComplete: @escaping (Result<[Float], Error>) -> Void) {
        guard !isRecording else { return }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mic_sampler_\(UUID().uuidString).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: Double(Self.sampleRate),
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false
        ]

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            let rec = try AVAudioRecorder(url: tempURL, settings: settings)
            rec.prepareToRecord()
            guard rec.record(forDuration: Self.maxRecordSeconds) else {
                onComplete(.failure(NSError(domain: "BeatPadSampler", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to start microphone recorder."])))
                return
            }

            recorder = rec
            recordingURL = tempURL
            completionHandler = onComplete
            startTime = Date()
            elapsedMs = 0
            isRecording = true

            progressTimer?.invalidate()
            progressTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                guard let self, let start = self.startTime else { return }
                let ms = Int64(Date().timeIntervalSince(start) * 1000.0)
                self.elapsedMs = min(Int64(Self.maxRecordSeconds * 1000.0), ms)
                if ms >= Int64(Self.maxRecordSeconds * 1000.0) || self.recorder?.isRecording == false {
                    self.stopRecording()
                }
            }
        } catch {
            isRecording = false
            onComplete(.failure(error))
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        progressTimer?.invalidate()
        progressTimer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        guard let url = recordingURL, let data = try? Data(contentsOf: url), data.count > 44 else {
            completionHandler?(.failure(NSError(domain: "BeatPadSampler", code: -2, userInfo: [NSLocalizedDescriptionKey: "No audio captured."])))
            completionHandler = nil
            return
        }

        let payload = data.subdata(in: 44..<data.count)
        let sampleCount = payload.count / 2
        var floats = [Float](repeating: 0, count: sampleCount)
        for i in 0..<sampleCount {
            floats[i] = Float(payload.readInt16LE(at: i * 2)) / 32768.0
        }
        try? FileManager.default.removeItem(at: url)

        let processed = Self.normalizeAudio(Self.trimSilence(floats))
        completionHandler?(.success(processed))
        completionHandler = nil
    }

    func playPreview(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("sampler_preview.wav")
        do {
            try Self.saveToWavFile(samples: samples, destinationURL: tempURL)
            previewPlayer?.stop()
            let player = try AVAudioPlayer(contentsOf: tempURL)
            player.prepareToPlay()
            player.play()
            previewPlayer = player
        } catch {
            previewPlayer = nil
        }
    }

    static func trimSilence(_ samples: [Float], threshold: Float = 0.02) -> [Float] {
        guard !samples.isEmpty else { return samples }
        var start = 0
        while start < samples.count && abs(samples[start]) < threshold {
            start += 1
        }
        var end = samples.count - 1
        while end > start && abs(samples[end]) < threshold {
            end -= 1
        }
        guard start < end else { return samples }
        return Array(samples[start...end])
    }

    static func normalizeAudio(_ samples: [Float]) -> [Float] {
        var maxPeak: Float = 0.0
        for s in samples {
            let a = abs(s)
            if a > maxPeak { maxPeak = a }
        }
        guard maxPeak > 0.001, maxPeak < 0.98 else { return samples }
        let scale = 0.95 / maxPeak
        return samples.map { min(1.0, max(-1.0, $0 * scale)) }
    }

    static func sliceAudio(_ samples: [Float], startFraction: Float, endFraction: Float) -> [Float] {
        guard !samples.isEmpty else { return [] }
        let s = Int(min(1.0, max(0.0, startFraction)) * Float(samples.count))
        let rawEnd = Int(min(1.0, max(0.0, endFraction)) * Float(samples.count))
        let e = min(samples.count, max(s + 100, rawEnd))
        guard s < e else { return samples }
        return Array(samples[s..<e])
    }

    static func saveToWavFile(samples: [Float], destinationURL: URL) throws {
        try FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let audioLength = UInt32(samples.count * 2)
        var data = WavUtils.makeWavHeader(
            audioByteLength: audioLength,
            sampleRate: UInt32(sampleRate),
            channels: 1,
            bitsPerSample: 16
        )
        data.reserveCapacity(44 + samples.count * 2)
        for sample in samples {
            let clamped = Int16(min(32767, max(-32768, Int(sample * 32767.0))))
            data.appendLittleEndian(clamped)
        }
        try data.write(to: destinationURL, options: .atomic)
    }
}
