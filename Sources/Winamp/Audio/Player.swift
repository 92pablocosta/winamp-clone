import AVFoundation
import AppKit
import Foundation

/// Ties the audio engine, the playlist, and the display together.
@MainActor
final class Player {
    let engine = AudioEngine()
    let playlist = Playlist()
    let analyzer = SpectrumAnalyzer()

    private(set) var state = PlayerDisplayState()

    /// Several things watch the player — the window, the Now Playing panel —
    /// so this is a list rather than a single closure.
    private var observers: [(PlayerDisplayState) -> Void] = []

    func observe(_ handler: @escaping (PlayerDisplayState) -> Void) {
        observers.append(handler)
        handler(state)
    }

    private var tick: Timer?

    /// Audio formats Core Audio can open. Ogg and Opus are not among them.
    ///
    /// Nonisolated because the library scanner reads it off the main actor, and
    /// an immutable set has nothing to protect.
    nonisolated static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "aif", "aiff", "wav", "caf", "flac", "alac", "mp4", "m4b",
    ]

    init() {
        state.volume = Double(engine.volume)
        engine.onPlaybackFinished = { [weak self] in
            self?.trackFinished()
        }
        engine.onTrackTransition = { [weak self] in
            self?.gaplessTransitionHappened()
        }
        // The handler runs on a real-time audio thread. `SpectrumAnalyzer` is
        // built for exactly that: everything it touches is preallocated.
        engine.installVisualizerTap { [analyzer] buffer in
            analyzer.process(buffer)
        }
        startTicking()
    }

    // MARK: - Opening files

    /// Adds files and folders. Returns how many tracks were added.
    @discardableResult
    func open(urls: [URL], replacingPlaylist: Bool = false, startPlaying: Bool = true) -> Int {
        let files = urls.flatMap { expand($0) }
        let tracks = files.compactMap { MetadataReader.read($0) }
        guard !tracks.isEmpty else { return 0 }

        if replacingPlaylist {
            playlist.replace(with: tracks)
        } else {
            playlist.append(contentsOf: tracks)
        }

        // Tags load asynchronously; the marquee updates when they arrive.
        for track in tracks {
            Task { [weak self] in
                let enriched = await MetadataReader.enrich(track)
                guard let self else { return }
                self.playlist.update(enriched)
                if self.playlist.current?.id == enriched.id {
                    self.applyCurrentTrackInfo(enriched)
                }
            }
        }

        if startPlaying, engine.duration == 0 || replacingPlaylist {
            if let first = playlist.current ?? playlist.select(0) {
                start(first)
            }
        }
        return tracks.count
    }

    private func expand(_ url: URL) -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            return []
        }
        guard isDirectory.boolValue else {
            return Self.supportedExtensions.contains(url.pathExtension.lowercased()) ? [url] : []
        }
        guard
            let walker = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        else { return [] }
        return walker.compactMap { $0 as? URL }
            .filter { Self.supportedExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    // MARK: - Transport

    func play() {
        if engine.duration == 0, let track = playlist.current ?? playlist.select(0) {
            start(track)
            return
        }
        engine.play()
        state.status = .playing
        publish()
    }

    /// Plays whatever the playlist currently points at, used when a track is
    /// picked from the playlist window.
    func playCurrent() {
        guard let track = playlist.current else { return }
        start(track)
    }

    func pause() {
        if engine.isPlaying {
            engine.pause()
            state.status = .paused
        } else if engine.duration > 0 {
            engine.play()
            state.status = .playing
        }
        publish()
    }

    func stop() {
        engine.stop()
        queuedTrack = nil
        analyzer.clear()
        state.status = .stopped
        state.elapsed = 0
        state.position = 0
        publish()
    }

    func next() {
        guard let track = playlist.advance() else {
            stop()
            return
        }
        start(track)
    }

    func previous() {
        guard let track = playlist.retreat() else { return }
        start(track)
    }

    /// Which track was handed to the engine to follow the current one. Kept so
    /// a transition can point the playlist at what actually started playing,
    /// rather than blindly advancing into whatever the list now holds.
    private var queuedTrack: Track?

    /// Queues the following track so it runs on with no gap. Silently does
    /// nothing when the formats differ, which is when gapless is impossible
    /// without interrupting playback.
    private func prepareGaplessFollowUp() {
        queuedTrack = nil
        guard let next = playlist.peekNext() else { return }
        if engine.prepareNext(next.url) { queuedTrack = next }
    }

    /// The engine ran straight on into the queued file. Catch the playlist and
    /// the display up to it, then queue whatever follows.
    private func gaplessTransitionHappened() {
        guard
            let queued = queuedTrack,
            let index = playlist.tracks.firstIndex(where: { $0.id == queued.id })
        else {
            trackFinished()
            return
        }
        playlist.select(index)
        applyCurrentTrackInfo(queued)
        state.status = .playing
        publish()
        prepareGaplessFollowUp()
    }

    private func start(_ track: Track) {
        do {
            try engine.load(track.url)
            applyCurrentTrackInfo(track)
            engine.play()
            state.status = .playing
            publish()
            prepareGaplessFollowUp()
        } catch {
            // A file that will not open should not stall the playlist.
            FileHandle.standardError.write(
                Data("audio: cannot open \(track.url.lastPathComponent): \(error)\n".utf8)
            )
            next()
        }
    }

    private func trackFinished() {
        guard let track = playlist.advance() else {
            stop()
            return
        }
        start(track)
    }

    private func applyCurrentTrackInfo(_ track: Track) {
        state.title = track.displayName
        state.duration = track.duration
        state.bitrate = track.bitrate
        state.sampleRate = track.sampleRate
        state.isStereo = track.isStereo
        publish()
    }

    // MARK: - Controls

    func seek(toFraction fraction: Double) {
        guard engine.duration > 0 else { return }
        engine.seek(to: max(0, min(1, fraction)) * engine.duration)
        refreshPosition()
    }

    func setVolume(_ value: Double) {
        state.volume = max(0, min(1, value))
        engine.volume = Float(state.volume)
        publish()
    }

    func setBalance(_ value: Double) {
        state.balance = max(-1, min(1, value))
        engine.balance = Float(state.balance)
        publish()
    }

    func toggleShuffle() {
        playlist.shuffle.toggle()
        state.shuffle = playlist.shuffle
        publish()
    }

    func toggleRepeat() {
        playlist.repeats.toggle()
        state.repeats = playlist.repeats
        publish()
    }

    func toggleTimeMode() {
        state.showRemainingTime.toggle()
        publish()
    }

    // MARK: - Display updates

    private func startTicking() {
        // Ten hertz: fast enough that the seconds never look late, slow enough
        // to stay invisible in a CPU graph.
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshPosition() }
        }
        RunLoop.main.add(timer, forMode: .common)
        tick = timer
    }

    /// Last values actually shown, so the clock only publishes when the panel
    /// would look different.
    private var shownSecond = -1
    private var shownThumbPixel = -1

    private func refreshPosition() {
        guard engine.duration > 0 else { return }
        let elapsed = engine.currentTime
        let position = elapsed / engine.duration

        // The readout shows whole seconds and the thumb moves in whole pixels.
        // Publishing ten times a second regardless invalidated the entire front
        // panel for changes nobody could see.
        let second = Int(state.showRemainingTime ? (engine.duration - elapsed) : elapsed)
        let thumbPixel = Int(position * (MainLayout.positionBar.width - 29))
        guard second != shownSecond || thumbPixel != shownThumbPixel else { return }
        shownSecond = second
        shownThumbPixel = thumbPixel

        state.elapsed = elapsed
        state.position = position
        publish()
    }

    private func publish() {
        for observer in observers { observer(state) }
    }
}
