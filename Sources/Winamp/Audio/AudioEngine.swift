import AVFoundation
import Foundation

/// The playback graph.
///
///     AVAudioPlayerNode → AVAudioUnitEQ (10 bands) → mainMixerNode → output
///
/// The ten bands are Winamp's own centre frequencies, and `AVAudioUnitEQ`
/// provides all ten natively — there is no reason to hand-roll biquads.
@MainActor
final class AudioEngine {
    /// Winamp's equalizer bands, in hertz.
    static let bands: [Float] = [60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000]

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let equalizer = AVAudioUnitEQ(numberOfBands: bands.count)

    private var file: AVAudioFile?
    /// Where the current segment started, so elapsed time survives seeking.
    private var segmentStartFrame: AVAudioFramePosition = 0
    /// Bumped whenever an in-flight segment is abandoned, so a completion
    /// handler from a segment we seeked away from cannot fire a track change.
    private var scheduleGeneration = 0
    private var isRunning = false

    /// Raised on the main actor when a track plays to its end by itself.
    var onPlaybackFinished: (() -> Void)?

    private(set) var isPlaying = false
    private(set) var duration: TimeInterval = 0

    init() {
        engine.attach(player)
        engine.attach(equalizer)

        for (index, frequency) in Self.bands.enumerated() {
            let band = equalizer.bands[index]
            band.filterType = .parametric
            band.frequency = frequency
            band.bandwidth = 1.0  // one octave, which is what ten bands implies
            band.gain = 0
            band.bypass = false
        }
        equalizer.globalGain = 0
        equalizer.bypass = true

        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        engine.connect(player, to: equalizer, format: format)
        engine.connect(equalizer, to: engine.mainMixerNode, format: format)
    }

    // MARK: - Transport

    /// Loads a file without starting playback.
    func load(_ url: URL) throws {
        stop()
        scheduleGeneration &+= 1
        let file = try AVAudioFile(forReading: url)
        self.file = file
        let format = file.processingFormat
        duration = format.sampleRate > 0 ? Double(file.length) / format.sampleRate : 0
        segmentStartFrame = 0

        // Reconnect at the file's own format so no sample rate conversion is
        // forced on the graph.
        engine.disconnectNodeOutput(player)
        engine.connect(player, to: equalizer, format: format)
    }

    func play() {
        guard let file else { return }
        do {
            if !isRunning {
                try engine.start()
                isRunning = true
            }
            if !player.isPlaying {
                if segmentStartFrame >= file.length { segmentStartFrame = 0 }
                scheduleFromCurrentPosition(file)
                player.play()
            }
            isPlaying = true
        } catch {
            FileHandle.standardError.write(Data("audio: cannot start engine: \(error)\n".utf8))
        }
    }

    func pause() {
        guard isPlaying else { return }
        // Remember where we are, because pausing a player node and resuming it
        // after a seek is not something the node tracks for us.
        segmentStartFrame = currentFrame
        player.pause()
        isPlaying = false
    }

    func stop() {
        scheduleGeneration &+= 1
        player.stop()
        isPlaying = false
        segmentStartFrame = 0
    }

    func seek(to time: TimeInterval) {
        guard let file else { return }
        let sampleRate = file.processingFormat.sampleRate
        let frame = AVAudioFramePosition(max(0, min(time, duration)) * sampleRate)
        let wasPlaying = isPlaying

        scheduleGeneration &+= 1
        player.stop()
        segmentStartFrame = min(frame, file.length)

        if wasPlaying {
            scheduleFromCurrentPosition(file)
            player.play()
            isPlaying = true
        }
    }

    private func scheduleFromCurrentPosition(_ file: AVAudioFile) {
        let remaining = AVAudioFrameCount(max(0, file.length - segmentStartFrame))
        guard remaining > 0 else { return }

        // The generation counter guards against a completion handler from a
        // segment we have already abandoned by seeking.
        let generation = scheduleGeneration
        player.scheduleSegment(
            file,
            startingFrame: segmentStartFrame,
            frameCount: remaining,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.scheduleGeneration == generation, self.isPlaying else { return }
                self.isPlaying = false
                self.onPlaybackFinished?()
            }
        }
    }

    // MARK: - Position

    /// Frames played since the file started, accounting for seeks.
    private var currentFrame: AVAudioFramePosition {
        guard
            let nodeTime = player.lastRenderTime,
            let playerTime = player.playerTime(forNodeTime: nodeTime)
        else { return segmentStartFrame }
        return segmentStartFrame + playerTime.sampleTime
    }

    var currentTime: TimeInterval {
        guard let file, file.processingFormat.sampleRate > 0 else { return 0 }
        let seconds = Double(currentFrame) / file.processingFormat.sampleRate
        return max(0, min(seconds, duration))
    }

    // MARK: - Levels

    var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = max(0, min(1, newValue)) }
    }

    /// -1 hard left through 0 centred to +1 hard right.
    var balance: Float {
        get { engine.mainMixerNode.pan }
        set { engine.mainMixerNode.pan = max(-1, min(1, newValue)) }
    }

    // MARK: - Equalizer

    var equalizerEnabled: Bool {
        get { !equalizer.bypass }
        set { equalizer.bypass = !newValue }
    }

    /// Band gains in decibels, -12 through +12, matching Winamp's range.
    func setGain(_ decibels: Float, forBand index: Int) {
        guard equalizer.bands.indices.contains(index) else { return }
        equalizer.bands[index].gain = max(-12, min(12, decibels))
    }

    func gain(forBand index: Int) -> Float {
        guard equalizer.bands.indices.contains(index) else { return 0 }
        return equalizer.bands[index].gain
    }

    var preamp: Float {
        get { equalizer.globalGain }
        set { equalizer.globalGain = max(-12, min(12, newValue)) }
    }

    /// Installs a tap on the mixer for the visualizer. The handler runs on a
    /// real-time audio thread: it must not allocate, lock, or touch AppKit.
    func installVisualizerTap(bufferSize: AVAudioFrameCount = 1024, _ handler: @escaping @Sendable (AVAudioPCMBuffer) -> Void) {
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        engine.mainMixerNode.removeTap(onBus: 0)
        // The `@Sendable` annotation is load-bearing, not decoration.
        // `installTap` takes an imported Objective-C block, which is not marked
        // sendable, so a closure written inside this `@MainActor` type would
        // inherit main-actor isolation. Swift 6 then compiles in an executor
        // check that traps the moment the real-time audio thread calls it —
        // SIGTRAP in `swift_task_isCurrentExecutorWithFlags`. Marking the
        // closure sendable makes it non-isolated, which is what a render
        // callback has to be.
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: bufferSize, format: format) {
            @Sendable buffer, _ in
            handler(buffer)
        }
    }
}
