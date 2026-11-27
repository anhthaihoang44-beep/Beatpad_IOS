import Foundation

/// Precision beat and bar clock backed by a strict DispatchSourceTimer.
final class MasterClock {
    private var bpm: Int
    private let beatsPerBar: Int
    private let onBeat: (Int) -> Void
    private let onBarBoundary: () -> Void

    private let queue = DispatchQueue(label: "com.beatpad.masterclock", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private var isRunning = false
    private var currentBeat = 0
    private(set) var startNanos: UInt64 = 0

    init(
        bpm: Int = 140,
        beatsPerBar: Int = 4,
        onBeat: @escaping (Int) -> Void = { _ in },
        onBarBoundary: @escaping () -> Void = {}
    ) {
        self.bpm = max(1, bpm)
        self.beatsPerBar = max(1, beatsPerBar)
        self.onBeat = onBeat
        self.onBarBoundary = onBarBoundary
    }

    func setBpm(_ newBpm: Int) {
        queue.async { [weak self] in
            guard let self else { return }
            self.bpm = max(1, newBpm)
            if self.isRunning {
                self.rescheduleInterval()
            }
        }
    }

    func currentBpm() -> Int {
        queue.sync { bpm }
    }

    func start() {
        queue.async { [weak self] in
            guard let self, !self.isRunning else { return }
            self.isRunning = true
            self.currentBeat = 0
            self.startNanos = DispatchTime.now().uptimeNanoseconds

            let timer = DispatchSource.makeTimerSource(flags: .strict, queue: self.queue)
            self.timer = timer
            let intervalNs = Quantizer.calculateBeatDurationNanos(bpm: self.bpm)
            timer.schedule(
                deadline: .now(),
                repeating: .nanoseconds(Int(intervalNs)),
                leeway: .microseconds(500)
            )
            timer.setEventHandler { [weak self] in
                self?.tick()
            }
            timer.resume()
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.timer?.cancel()
            self.timer = nil
        }
    }

    private func rescheduleInterval() {
        guard let timer else { return }
        let intervalNs = Quantizer.calculateBeatDurationNanos(bpm: bpm)
        timer.schedule(
            deadline: .now() + .nanoseconds(Int(intervalNs)),
            repeating: .nanoseconds(Int(intervalNs)),
            leeway: .microseconds(500)
        )
    }

    private func tick() {
        guard isRunning else { return }
        let beat = currentBeat
        currentBeat = (currentBeat + 1) % beatsPerBar
        onBeat(beat)
        if beat == 0 {
            onBarBoundary()
        }
    }
}
