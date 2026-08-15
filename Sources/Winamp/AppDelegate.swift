import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: MainWindow?
    private let player = Player()
    private var nowPlaying: NowPlaying?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `--skin <path>` applies a skin before anything is built, so a render
        // shows that skin rather than the default.
        if let skinPath = Self.flagValue("--skin") {
            _ = SkinStore.shared.apply(url: URL(fileURLWithPath: skinPath))
        } else {
            SkinLibrary.restoreLastUsed()
        }
        let window = MainWindow(player: player)

        if Self.renderPath() != nil {
            // Offscreen rendering has no audio, so give the panel something to
            // show. Every readout is exercised.
            var state = player.state
            state.title = "winamp 0.1 - macos"
            state.bitrate = 192
            state.sampleRate = 44100
            state.duration = 218
            state.elapsed = 67
            state.status = .playing
            state.position = 67.0 / 218.0
            window.state = state
            window.playerView.visualizerView.loadSampleFrame()
        }

        if !WindowManager.shared.restorePosition(of: window) {
            positionForFirstLaunch(window)
        }
        window.library.load()

        // Registering as a Now Playing app is also what earns the media keys,
        // so no event tap or accessibility grant is needed.
        let nowPlaying = NowPlaying(player: player)
        player.observe { state in nowPlaying.update(with: state) }
        self.nowPlaying = nowPlaying
        window.makeKeyAndOrderFront(nil)
        mainWindow = window

        // `--render <path>` draws the window offscreen and exits. Screen
        // capture needs a Screen Recording grant and captures whatever happens
        // to be on top; this renders the view code itself, which is what a
        // coordinate check actually wants to inspect.
        if let path = Self.renderPath() {
            renderToFile(window, path: path)

            // The equalizer too, with the sliders in a shape that exercises the
            // film strip and the response curve rather than a flat line.
            let equalizer = EqualizerWindow(player: player)
            equalizer.equalizerView.isEnabled = true
            equalizer.equalizerView.preamp = 0.2
            equalizer.equalizerView.gains = [0.6, 0.45, 0.1, -0.2, -0.35, -0.1, 0.25, 0.5, 0.6, 0.65]
            renderView(
                equalizer.equalizerView,
                path: (path as NSString).deletingPathExtension + "-eq.png"
            )

            // And the playlist, with entries long enough to exercise the
            // truncation and the right-aligned durations.
            let playlist = PlaylistWindow(player: player)
            playlist.listView.tracks = Self.sampleTracks()
            playlist.listView.currentIndex = 1
            playlist.listView.selection = [3]
            renderView(
                playlist.listView,
                path: (path as NSString).deletingPathExtension + "-playlist.png"
            )

            // And the library, with a search in progress.
            let libraryWindow = LibraryWindow(player: player, library: window.library)
            libraryWindow.libraryView.query = "reference"
            libraryWindow.libraryView.entries = Self.sampleTracks().map {
                MediaLibrary.Entry(
                    path: $0.url.path, title: $0.title, artist: $0.artist, album: nil,
                    duration: $0.duration, sampleRate: $0.sampleRate,
                    channelCount: $0.channelCount, bitrate: $0.bitrate
                )
            }
            libraryWindow.libraryView.selection = [2]
            libraryWindow.libraryView.statusText = "5 of 1284"
            renderView(
                libraryWindow.libraryView,
                path: (path as NSString).deletingPathExtension + "-library.png"
            )

            NSApp.terminate(nil)
        }

        if CommandLine.arguments.contains("--selftest") {
            SelfTest.run()
        }

        if let path = Self.flagValue("--audiotest") {
            runAudioSelfTest(path: path)
        }

        // `--play <file>` starts a file and keeps running, for manual testing
        // and for measuring what the player actually costs while working.
        if let path = Self.flagValue("--play") {
            player.open(urls: [URL(fileURLWithPath: path)], replacingPlaylist: true)
        }

        if let folder = Self.flagValue("--gaplesstest") {
            runGaplessSelfTest(folder: folder)
        }
    }

    /// `--audiotest <file>` plays a file for a moment and reports whether the
    /// graph actually ran: loaded, started, and the clock advanced. Exits
    /// non-zero on failure so it can be scripted.
    private func runAudioSelfTest(path: String) {
        let url = URL(fileURLWithPath: path)
        let added = player.open(urls: [url], replacingPlaylist: true)
        guard added > 0 else {
            print("audiotest: FAIL — no track loaded from \(path)")
            exit(1)
        }

        Timer.scheduledTimer(withTimeInterval: 0.9, repeats: false) { [player] _ in
            MainActor.assumeIsolated {
                let state = player.state
                var failures: [String] = []

                if state.status != .playing { failures.append("status is \(state.status), not playing") }
                if state.duration <= 0 { failures.append("duration is \(state.duration)") }
                if state.elapsed < 0.3 {
                    failures.append("clock did not advance (elapsed \(state.elapsed))")
                }
                if state.sampleRate != 44100 { failures.append("sample rate \(state.sampleRate ?? -1)") }
                if !state.isStereo { failures.append("not detected as stereo") }

                // The visualizer tap and the FFT have to have actually run.
                var bars = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)
                var waveform = bars
                player.analyzer.snapshot(into: &bars, waveform: &waveform)
                let loudest = bars.max() ?? 0
                let moved = waveform.contains { abs($0) > 0.001 }
                if loudest <= 0.01 { failures.append("analyzer is silent (peak \(loudest))") }
                if !moved { failures.append("oscilloscope waveform is flat") }

                if failures.isEmpty {
                    print(
                        String(
                            format: "audiotest: PASS — %@ playing, %.2fs of %.2fs, %d Hz, stereo",
                            state.title, state.elapsed, state.duration, state.sampleRate ?? 0
                        )
                    )
                    exit(0)
                }
                print("audiotest: FAIL — " + failures.joined(separator: "; "))
                exit(1)
            }
        }
    }

    /// `--gaplesstest <folder>` plays two short files back to back and checks
    /// that the second one took over without the engine stopping, and that the
    /// clock rebased onto it rather than continuing to climb.
    private func runGaplessSelfTest(folder: String) {
        let directory = URL(fileURLWithPath: folder)
        let first = directory.appendingPathComponent("a.wav")
        let second = directory.appendingPathComponent("b.wav")

        let added = player.open(urls: [first, second], replacingPlaylist: true)
        guard added == 2 else {
            print("gaplesstest: FAIL — expected 2 tracks, got \(added)")
            exit(1)
        }

        // Each file is 1.2s, so by 1.7s the second must be playing.
        Timer.scheduledTimer(withTimeInterval: 1.7, repeats: false) { [player] _ in
            MainActor.assumeIsolated {
                var failures: [String] = []
                let state = player.state
                let index = player.playlist.currentIndex ?? -1

                if state.status != .playing {
                    failures.append("stopped instead of running on (status \(state.status))")
                }
                if index != 1 {
                    failures.append("playlist is on track \(index + 1), expected 2")
                }
                if state.title != "b" {
                    failures.append("display shows \(state.title), expected b")
                }
                // The clock must have rebased onto the new track, not kept
                // climbing past the first one's length.
                if state.elapsed > 1.0 {
                    failures.append(
                        String(format: "clock did not rebase (elapsed %.2fs)", state.elapsed)
                    )
                }
                if state.elapsed <= 0.05 {
                    failures.append(
                        String(format: "clock did not advance on track 2 (%.2fs)", state.elapsed)
                    )
                }

                if failures.isEmpty {
                    print(
                        String(
                            format: "gaplesstest: PASS — on track 2 (%@) at %.2fs, never stopped",
                            state.title, state.elapsed
                        )
                    )
                    exit(0)
                }
                print("gaplesstest: FAIL — " + failures.joined(separator: "; "))
                exit(1)
            }
        }
    }

    /// Placeholder rows for the offscreen render: made-up names, long enough to
    /// exercise truncation and the right-aligned duration column.
    private static func sampleTracks() -> [Track] {
        let rows: [(String, String, TimeInterval)] = [
            ("Test Signal", "Sine Sweep", 218),
            ("Test Signal", "Square Wave in A Minor", 194),
            ("Reference Tones", "Pink Noise (Extended Calibration Mix)", 402),
            ("Reference Tones", "Impulse", 97),
            ("Bench Material", "Silence", 33),
        ]
        return rows.map { artist, title, duration in
            Track(
                url: URL(fileURLWithPath: "/dev/null/\(title).mp3"),
                title: title, artist: artist, duration: duration,
                sampleRate: 44100, channelCount: 2, bitrate: 192
            )
        }
    }

    private static func flagValue(_ flag: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
            return nil
        }
        return arguments[index + 1]
    }

    private static func renderPath() -> String? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--render"), flag + 1 < arguments.count else {
            return nil
        }
        return arguments[flag + 1]
    }

    private func renderToFile(_ window: MainWindow, path: String) {
        renderView(window.playerView, path: path)
    }

    private func renderView(_ view: NSView, path: String) {
        view.layoutSubtreeIfNeeded()
        guard let representation = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            FileHandle.standardError.write(Data("render: cannot allocate bitmap\n".utf8))
            return
        }
        view.cacheDisplay(in: view.bounds, to: representation)
        guard let data = representation.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write(Data("render: cannot encode png\n".utf8))
            return
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("rendered \(representation.pixelsWide)x\(representation.pixelsHigh) to \(path)")
        } catch {
            FileHandle.standardError.write(Data("render: \(error)\n".utf8))
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Files opened from Finder, or dropped on the Dock icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        let skins = urls.filter { SkinLibrary.isSkin($0) }
        if let skin = skins.last { SkinLibrary.apply(skin) }

        let audio = urls.filter { !SkinLibrary.isSkin($0) }
        if !audio.isEmpty {
            player.open(urls: audio, replacingPlaylist: true)
        }
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        for (title, action) in [
            ("Play", #selector(dockPlay)), ("Pause", #selector(dockPause)),
            ("Stop", #selector(dockStop)), ("Next", #selector(dockNext)),
            ("Previous", #selector(dockPrevious)),
        ] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        return menu
    }

    @objc private func dockPlay() { player.play() }
    @objc private func dockPause() { player.pause() }
    @objc private func dockStop() { player.stop() }
    @objc private func dockNext() { player.next() }
    @objc private func dockPrevious() { player.previous() }

    func applicationWillTerminate(_ notification: Notification) {
        WindowManager.shared.savePositions()
        mainWindow?.library.save()
    }

    /// Upper-left quadrant, roughly where Winamp used to land on a fresh
    /// install. Phase 9 replaces this with restored positions.
    private func positionForFirstLaunch(_ window: SkinWindow) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = CGPoint(
            x: visible.minX + 80,
            y: visible.maxY - window.frame.height - 80
        )
        window.setFrameOrigin(origin)
    }
}
