import Foundation
import AVFoundation
import Combine

/// Low-latency polyphonic audio engine backed by AVAudioEngine, preloaded PCM buffers, and a master beat clock.
final class AudioEngine: ObservableObject, AudioEngineProtocol {
    static let shared = AudioEngine()

    @Published private(set) var isPreloaded = false
    @Published private(set) var activeLoops: Set<Int> = []
    @Published private(set) var pendingLoops: Set<Int> = []
    @Published private(set) var currentBpm: Int = 140
    @Published private(set) var isMetronomeActive = false
    @Published private(set) var isQuantizeEnabled = true
    @Published private(set) var currentSide: PackSide = .sideA

    var isPreloadedPublisher: AnyPublisher<Bool, Never> { $isPreloaded.eraseToAnyPublisher() }
    var activeLoopsPublisher: AnyPublisher<Set<Int>, Never> { $activeLoops.eraseToAnyPublisher() }
    var pendingLoopsPublisher: AnyPublisher<Set<Int>, Never> { $pendingLoops.eraseToAnyPublisher() }
    var currentBpmPublisher: AnyPublisher<Int, Never> { $currentBpm.eraseToAnyPublisher() }
    var isMetronomeActivePublisher: AnyPublisher<Bool, Never> { $isMetronomeActive.eraseToAnyPublisher() }
    var isQuantizeEnabledPublisher: AnyPublisher<Bool, Never> { $isQuantizeEnabled.eraseToAnyPublisher() }
    var currentSidePublisher: AnyPublisher<PackSide, Never> { $currentSide.eraseToAnyPublisher() }

    var currentBpmValue: Int { currentBpm }
    var currentSideValue: PackSide { currentSide }
    var isQuantizeEnabledValue: Bool { isQuantizeEnabled }

    private let engine = AVAudioEngine()
    private let varispeedNode = AVAudioUnitVarispeed()
    private let renderFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: Double(AppConfig.sampleRate),
        channels: 2,
        interleaved: false
    )!

    private var loopPlayers: [Int: AVAudioPlayerNode] = [:]
    private var oneShotPool: [AVAudioPlayerNode] = []
    private var nextOneShotVoice = 0
    private let oneShotPoolSize = 16

    private let metroHighPlayer = AVAudioPlayerNode()
    private let metroLowPlayer = AVAudioPlayerNode()
    private var metroHighBuffer: AVAudioPCMBuffer?
    private var metroLowBuffer: AVAudioPCMBuffer?

    private var buffersA: [Int: AVAudioPCMBuffer] = [:]
    private var buffersB: [Int: AVAudioPCMBuffer] = [:]
    private var currentPack: SoundPack?
    private var engineBpm: Int = 140
    private var engineSide: PackSide = .sideA
    private var engineMetronomeActive = false
    private var engineQuantizeEnabled = true

    private let stateQueue = DispatchQueue(label: "com.beatpad.audioengine.state")
    private lazy var masterClock = MasterClock(
        bpm: 140,
        beatsPerBar: 4,
        onBeat: { [weak self] beatIndex in
            guard let self else { return }
            let metroOn = self.stateQueue.sync { self.engineMetronomeActive }
            if metroOn {
                self.playMetronomeTick(isAccent: beatIndex == 0)
            }
        },
        onBarBoundary: { [weak self] in
            self?.triggerPendingLoopsOnBarBoundary()
        }
    )

    private var interruptionObserver: NSObjectProtocol?

    init() {
        setupAudioGraph()
        interruptionObserver = PCMBufferDecoder.observeInterruptions(
            onBegan: { [weak self] in self?.pauseAll() },
            onEnded: { [weak self] in self?.resumeAll() }
        )
    }

    deinit {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        releaseEngine()
    }

    private func setupAudioGraph() {
        let nodes = PCMBufferDecoder.configureAudioGraph(
            engine: engine,
            varispeed: varispeedNode,
            format: renderFormat,
            oneShotPoolSize: oneShotPoolSize,
            metroHigh: metroHighPlayer,
            metroLow: metroLowPlayer
        )
        loopPlayers = nodes.loops
        oneShotPool = nodes.oneShots
    }

    private func ensureEngineRunning() {
        if !engine.isRunning {
            try? engine.start()
        }
    }

    func preload(pack: SoundPack) async -> Bool {
        await MainActor.run { self.isPreloaded = false }
        stopAll()

        let decoded = await Task.detached(priority: .userInitiated) { [renderFormat] in
            PCMBufferDecoder.loadPackBuffers(pack: pack, targetFormat: renderFormat)
        }.value

        stateQueue.sync {
            self.buffersA = decoded.a
            self.buffersB = decoded.b
            self.metroHighBuffer = decoded.metroH
            self.metroLowBuffer = decoded.metroL
            self.currentPack = pack
            self.engineBpm = pack.bpm
        }

        await MainActor.run {
            self.currentBpm = pack.bpm
            self.varispeedNode.rate = 1.0
            self.isPreloaded = true
        }
        masterClock.setBpm(pack.bpm)
        ensureEngineRunning()
        masterClock.start()
        return true
    }

    func onPadDown(index: Int) {
        let context: (SoundPack, AVAudioPCMBuffer, Int, Bool)? = stateQueue.sync {
            guard let pack = currentPack,
                  let buffer = bufferForPad(index, side: engineSide) else {
                return nil
            }
            return (pack, buffer, engineBpm, engineQuantizeEnabled)
        }
        guard let (pack, buffer, bpmSnapshot, quantizeSnapshot) = context,
              let pad = pack.pads.first(where: { $0.index == index }) else {
            return
        }

        ensureEngineRunning()
        varispeedNode.rate = Quantizer.calculatePlaybackRate(currentBpm: bpmSnapshot, packBpm: pack.bpm)

        if pad.mode == .oneShot {
            triggerOneShot(buffer: buffer)
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.activeLoops.contains(index) {
                    self.stopPad(index: index)
                } else if self.pendingLoops.contains(index) {
                    self.pendingLoops.remove(index)
                } else if quantizeSnapshot {
                    self.pendingLoops.insert(index)
                } else {
                    self.startLoopPlayer(index: index, buffer: buffer)
                }
            }
        }
    }

    func onPadUp(index: Int) {}

    func stopPad(index: Int) {
        loopPlayers[index]?.stop()
        DispatchQueue.main.async { [weak self] in
            self?.activeLoops.remove(index)
            self?.pendingLoops.remove(index)
        }
    }

    func stopAll() {
        for player in loopPlayers.values { player.stop() }
        for player in oneShotPool { player.stop() }
        DispatchQueue.main.async { [weak self] in
            self?.activeLoops = []
            self?.pendingLoops = []
        }
    }

    func pauseAll() {
        engine.pause()
        masterClock.stop()
    }

    func resumeAll() {
        ensureEngineRunning()
        masterClock.start()
    }

    func setBpm(_ newBpm: Int) {
        let clamped = min(240, max(40, newBpm))
        masterClock.setBpm(clamped)
        let packBpm = stateQueue.sync { () -> Int in
            engineBpm = clamped
            return currentPack?.bpm ?? clamped
        }
        let rate = Quantizer.calculatePlaybackRate(currentBpm: clamped, packBpm: packBpm)
        DispatchQueue.main.async { [weak self] in
            self?.currentBpm = clamped
            self?.varispeedNode.rate = rate
        }
    }

    func toggleMetronome() {
        let next = stateQueue.sync { () -> Bool in
            engineMetronomeActive.toggle()
            return engineMetronomeActive
        }
        DispatchQueue.main.async { [weak self] in
            self?.isMetronomeActive = next
        }
    }

    func setQuantizeEnabled(_ enabled: Bool) {
        stateQueue.sync { engineQuantizeEnabled = enabled }
        DispatchQueue.main.async { [weak self] in
            self?.isQuantizeEnabled = enabled
        }
    }

    @discardableResult
    func toggleSide() -> PackSide {
        let newSide = stateQueue.sync { () -> PackSide in
            engineSide = engineSide.toggled()
            return engineSide
        }
        DispatchQueue.main.async { [weak self] in
            self?.currentSide = newSide
        }

        let active = activeLoops
        if !active.isEmpty {
            stateQueue.sync {
                for idx in active {
                    loopPlayers[idx]?.stop()
                    if let buffer = bufferForPad(idx, side: newSide) {
                        startLoopPlayer(index: idx, buffer: buffer)
                    }
                }
            }
        }
        return newSide
    }

    func playMetronomeTick(isAccent: Bool) {
        let buffer = stateQueue.sync { () -> AVAudioPCMBuffer? in
            if isAccent {
                if metroHighBuffer == nil, let url = AssetLocator.url(for: "samples/metronome_high.wav") {
                    metroHighBuffer = PCMBufferDecoder.decode(url: url, targetFormat: renderFormat)
                }
                return metroHighBuffer
            } else {
                if metroLowBuffer == nil, let url = AssetLocator.url(for: "samples/metronome_low.wav") {
                    metroLowBuffer = PCMBufferDecoder.decode(url: url, targetFormat: renderFormat)
                }
                return metroLowBuffer
            }
        }
        guard let buffer else { return }
        ensureEngineRunning()
        let player = isAccent ? metroHighPlayer : metroLowPlayer
        player.stop()
        player.volume = 0.75
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    func releaseEngine() {
        masterClock.stop()
        stopAll()
        engine.stop()
    }

    private func triggerOneShot(buffer: AVAudioPCMBuffer) {
        guard !oneShotPool.isEmpty else { return }
        let voice = oneShotPool[nextOneShotVoice]
        nextOneShotVoice = (nextOneShotVoice + 1) % oneShotPool.count
        voice.stop()
        voice.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        voice.play()
    }

    private func triggerPendingLoopsOnBarBoundary() {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.pendingLoops.isEmpty else { return }
            let pending = self.pendingLoops
            self.pendingLoops = []
            self.stateQueue.sync {
                for padIndex in pending {
                    if let buffer = self.bufferForPad(padIndex, side: self.engineSide) {
                        self.startLoopPlayer(index: padIndex, buffer: buffer)
                    }
                }
            }
        }
    }

    private func startLoopPlayer(index: Int, buffer: AVAudioPCMBuffer) {
        guard let player = loopPlayers[index] else { return }
        ensureEngineRunning()
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        player.play()
        DispatchQueue.main.async { [weak self] in
            self?.activeLoops.insert(index)
        }
    }

    private func bufferForPad(_ index: Int, side: PackSide) -> AVAudioPCMBuffer? {
        side == .sideA ? buffersA[index] : buffersB[index]
    }
}
