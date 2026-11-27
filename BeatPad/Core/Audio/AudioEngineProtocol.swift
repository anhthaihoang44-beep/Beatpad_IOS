import Foundation
import AVFoundation
import Combine

protocol AudioEngineProtocol: AnyObject {
    var isPreloadedPublisher: AnyPublisher<Bool, Never> { get }
    var activeLoopsPublisher: AnyPublisher<Set<Int>, Never> { get }
    var pendingLoopsPublisher: AnyPublisher<Set<Int>, Never> { get }
    var currentBpmPublisher: AnyPublisher<Int, Never> { get }
    var isMetronomeActivePublisher: AnyPublisher<Bool, Never> { get }
    var isQuantizeEnabledPublisher: AnyPublisher<Bool, Never> { get }
    var currentSidePublisher: AnyPublisher<PackSide, Never> { get }

    var currentBpmValue: Int { get }
    var currentSideValue: PackSide { get }
    var isQuantizeEnabledValue: Bool { get }

    func preload(pack: SoundPack) async -> Bool
    func onPadDown(index: Int)
    func onPadUp(index: Int)
    func stopPad(index: Int)
    func stopAll()
    func pauseAll()
    func resumeAll()
    func setBpm(_ newBpm: Int)
    func toggleMetronome()
    func setQuantizeEnabled(_ enabled: Bool)
    @discardableResult func toggleSide() -> PackSide
    func playMetronomeTick(isAccent: Bool)
    func releaseEngine()
}

struct DecodedPackBuffers {
    let buffersA: [Int: AVAudioPCMBuffer]
    let buffersB: [Int: AVAudioPCMBuffer]
    let metroHigh: AVAudioPCMBuffer?
    let metroLow: AVAudioPCMBuffer?
}

enum PCMBufferDecoder {
    static func preloadAll(pack: SoundPack, targetFormat: AVAudioFormat) async -> DecodedPackBuffers {
        await Task.detached(priority: .userInitiated) {
            var mapA: [Int: AVAudioPCMBuffer] = [:]
            var mapB: [Int: AVAudioPCMBuffer] = [:]
            for pad in pack.pads {
                if let urlA = AssetLocator.url(for: pad.fileA),
                   let bufA = decode(url: urlA, targetFormat: targetFormat) {
                    mapA[pad.index] = bufA
                }
                if let urlB = AssetLocator.url(for: pad.fileB),
                   let bufB = decode(url: urlB, targetFormat: targetFormat) {
                    mapB[pad.index] = bufB
                }
            }
            let high = AssetLocator.url(for: "samples/metronome_high.wav")
                .flatMap { decode(url: $0, targetFormat: targetFormat) }
            let low = AssetLocator.url(for: "samples/metronome_low.wav")
                .flatMap { decode(url: $0, targetFormat: targetFormat) }
            return DecodedPackBuffers(buffersA: mapA, buffersB: mapB, metroHigh: high, metroLow: low)
        }.value
    }

    static func decode(url: URL, targetFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let sourceFormat = file.processingFormat
        let sourceFrameCount = AVAudioFrameCount(file.length)
        guard sourceFrameCount > 0,
              let sourceBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: sourceFrameCount) else {
            return nil
        }

        do {
            try file.read(into: sourceBuffer)
        } catch {
            return nil
        }

        if sourceFormat == targetFormat {
            return sourceBuffer
        }

        guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
            return nil
        }
        let ratio = targetFormat.sampleRate / sourceFormat.sampleRate
        let targetCapacity = AVAudioFrameCount(Double(sourceBuffer.frameLength) * ratio) + 32
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetCapacity) else {
            return nil
        }

        var provided = false
        var convError: NSError?
        let status = converter.convert(to: outputBuffer, error: &convError) { _, outStatus in
            if provided {
                outStatus.pointee = .endOfStream
                return nil
            }
            provided = true
            outStatus.pointee = .haveData
            return sourceBuffer
        }
        guard status != .error, convError == nil else { return nil }
        return outputBuffer
    }

    static func loadPackBuffers(
        pack: SoundPack,
        targetFormat: AVAudioFormat
    ) -> (a: [Int: AVAudioPCMBuffer], b: [Int: AVAudioPCMBuffer], metroH: AVAudioPCMBuffer?, metroL: AVAudioPCMBuffer?) {
        var mapA: [Int: AVAudioPCMBuffer] = [:]
        var mapB: [Int: AVAudioPCMBuffer] = [:]
        for pad in pack.pads {
            if let urlA = AssetLocator.url(for: pad.fileA),
               let bufA = decode(url: urlA, targetFormat: targetFormat) {
                mapA[pad.index] = bufA
            }
            if let urlB = AssetLocator.url(for: pad.fileB),
               let bufB = decode(url: urlB, targetFormat: targetFormat) {
                mapB[pad.index] = bufB
            }
        }
        let high = AssetLocator.url(for: "samples/metronome_high.wav").flatMap { decode(url: $0, targetFormat: targetFormat) }
        let low = AssetLocator.url(for: "samples/metronome_low.wav").flatMap { decode(url: $0, targetFormat: targetFormat) }
        return (mapA, mapB, high, low)
    }

    static func configureAudioGraph(
        engine: AVAudioEngine,
        varispeed: AVAudioUnitVarispeed,
        format: AVAudioFormat,
        oneShotPoolSize: Int,
        metroHigh: AVAudioPlayerNode,
        metroLow: AVAudioPlayerNode
    ) -> (loops: [Int: AVAudioPlayerNode], oneShots: [AVAudioPlayerNode]) {
        engine.attach(varispeed)
        engine.connect(varispeed, to: engine.mainMixerNode, format: format)

        var loopPlayers: [Int: AVAudioPlayerNode] = [:]
        for pad in 0..<AppConfig.numPads {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: varispeed, format: format)
            loopPlayers[pad] = player
        }

        var oneShotPool: [AVAudioPlayerNode] = []
        for _ in 0..<oneShotPoolSize {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: varispeed, format: format)
            oneShotPool.append(player)
        }

        engine.attach(metroHigh)
        engine.attach(metroLow)
        engine.connect(metroHigh, to: engine.mainMixerNode, format: format)
        engine.connect(metroLow, to: engine.mainMixerNode, format: format)
        engine.prepare()
        return (loopPlayers, oneShotPool)
    }

    static func observeInterruptions(
        onBegan: @escaping () -> Void,
        onEnded: @escaping () -> Void
    ) -> NSObjectProtocol {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { notification in
            guard
                let info = notification.userInfo,
                let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                let type = AVAudioSession.InterruptionType(rawValue: rawType)
            else { return }
            if type == .began { onBegan() }
            else if type == .ended { onEnded() }
        }
    }
}
