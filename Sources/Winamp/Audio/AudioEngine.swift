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

    /// The node's own clock keeps running across a gapless transition, so the
    /// current track's elapsed time is measured from this baseline rather than
    /// from zero.
    private var clockBase: AVAudioFramePosition = 0
    /// Length of the segment currently scheduled, used to rebase the clock
    /// exactly when a transition happens.
    private var scheduledFrames: AVAudioFramePosition = 0
    /// The next track, already queued on the node.
    private var queuedFile: AVAudioFile?
    private var isRunning = false

    /// Raised on the main actor when a track plays to its end by itself.
    var onPlaybackFinished: (() -> Void)?
    /// Raised when a gapless transition moved playback onto the queued track.
    var onTrackTransition: (() -> Void)?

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
        clockBase = 0
        queuedFile = nil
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
        // player.stop() resets the node's sample clock to zero.
        clockBase = 0
        queuedFile = nil
    }

    func seek(to time: TimeInterval) {
        guard let file else { return }
        let sampleRate = file.processingFormat.sampleRate
        let frame = AVAudioFramePosition(max(0, min(time, duration)) * sampleRate)
        let wasPlaying = isPlaying

        scheduleGeneration &+= 1
        player.stop()
        clockBase = 0
        queuedFile = nil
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
        scheduledFrames = AVAudioFramePosition(remaining)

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
                self.segmentDidFinish()
            }
        }
    }

    /// The scheduled segment reached its end. Either the next track is already
    /// queued on the node and playing seamlessly, or playback is over.
    private func segmentDidFinish() {
        if let queued = queuedFile {
            // Rebase the clock by exactly the number of frames just played,
            // rather than by reading the node now: the callback arrives on a
            // hop to the main actor, and by then the node has moved on.
            clockBase += scheduledFrames
            file = queued
            queuedFile = nil
            segmentStartFrame = 0
            scheduledFrames = queued.length
            duration =
                queued.processingFormat.sampleRate > 0
                ? Double(queued.length) / queued.processingFormat.sampleRate
                : 0
            onTrackTransition?()
            return
        }
        isPlaying = false
        onPlaybackFinished?()
    }

    // MARK: - Gapless

    /// Queues the next track on the same node so it runs straight on from the
    /// current one with no silence between.
    ///
    /// Only possible when the two files share a processing format: a different
    /// sample rate would need the node reconnected, which cannot happen without
    /// interrupting what is playing. The caller falls back to loading normally.
    @discardableResult
    func prepareNext(_ url: URL) -> Bool {
        guard let file, isPlaying, queuedFile == nil else { return false }
        guard let next = try? AVAudioFile(forReading: url) else { return false }
        guard next.processingFormat == file.processingFormat else { return false }
        guard next.length > 0 else { return false }

        queuedFile = next
        player.scheduleFile(next, at: nil, completionCallbackType: .dataPlayedBack) {
            [weak self] _ in
            Task { @MainActor in
                guard let self, self.queuedFile == nil, self.isPlaying else { return }
                // The queued file has now itself finished.
                self.isPlaying = false
                self.onPlaybackFinished?()
            }
        }
        return true
    }

    /// Drops any queued track, for when the playlist changes under us.
    func cancelQueuedNext() {
        guard queuedFile != nil else { return }
        queuedFile = nil
        // The only way to unschedule is to stop and reschedule what remains.
        let resumeAt = currentTime
        seek(to: resumeAt)
    }

    var hasQueuedNext: Bool { queuedFile != nil }

    // MARK: - Position

    /// Frames played within the current track, accounting for seeks and for
    /// gapless transitions that leave the node's own clock running.
    private var currentFrame: AVAudioFramePosition {
        guard
            let nodeTime = player.lastRenderTime,
            let playerTime = player.playerTime(forNodeTime: nodeTime)
        else { return segmentStartFrame }
        return segmentStartFrame + max(0, playerTime.sampleTime - clockBase)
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
