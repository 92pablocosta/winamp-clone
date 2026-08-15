import Foundation

/// Logic checks for the parts of the app that cannot live in `WinampCheck`,
/// because they depend on AppKit or AVFoundation and so belong to this target.
///
/// Run with `Winamp --selftest`; exits non-zero on failure.
@MainActor
enum SelfTest {
    private static var failures: [String] = []

    static func run() -> Never {
        failures = []

        playlistOrdering()
        playlistFiles()
        timeFormatting()
        windowSnapping()

        if failures.isEmpty {
            print("selftest: PASS")
            exit(0)
        }
        for failure in failures {
            print("selftest: FAIL — \(failure)")
        }
        exit(1)
    }

    private static func expect(_ condition: Bool, _ message: @autoclosure () -> String) {
        if !condition { failures.append(message()) }
    }

    // MARK: - Playlist

    private static func track(_ name: String) -> Track {
        Track(
            url: URL(fileURLWithPath: "/tmp/\(name).mp3"),
            title: name, artist: nil, duration: 60,
            sampleRate: 44100, channelCount: 2, bitrate: 128
        )
    }

    private static func names(_ playlist: Playlist) -> [String] {
        playlist.tracks.map(\.title)
    }

    private static func playlistOrdering() {
        // Dropping a row further down lands it *before* the row it was dropped
        // on, because lifting it out shifts everything below up by one. This is
        // the arithmetic most likely to be off by one.
        var playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.move([0], to: 3)
        expect(names(playlist) == ["b", "c", "a", "d", "e"], "move one down: \(names(playlist))")

        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.move([3], to: 0)
        expect(names(playlist) == ["d", "a", "b", "c", "e"], "move one up: \(names(playlist))")

        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.move([0, 1], to: 4)
        expect(names(playlist) == ["c", "d", "a", "b", "e"], "move a block: \(names(playlist))")

        // A non-contiguous selection keeps its relative order.
        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.move([0, 4], to: 2)
        expect(names(playlist) == ["b", "a", "e", "c", "d"], "move a split selection: \(names(playlist))")

        // Whatever is playing keeps playing, wherever it ends up.
        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.select(2)
        playlist.move([0], to: 5)
        expect(playlist.current?.title == "c", "reordering changed the playing track")

        // Removing rows must not shift the playing track either.
        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.select(3)
        playlist.remove(atOffsets: IndexSet([0, 1]))
        expect(playlist.current?.title == "d", "removal changed the playing track")

        // Shuffle plays everything once before repeating.
        playlist = Playlist()
        playlist.replace(with: ["a", "b", "c", "d", "e"].map(track))
        playlist.shuffle = true
        playlist.select(0)
        var seen: Set<String> = [playlist.current?.title ?? ""]
        for _ in 0..<4 {
            if let next = playlist.advance() { seen.insert(next.title) }
        }
        expect(seen.count == 5, "shuffle repeated a track before exhausting the list: \(seen.count)")
    }

    private static func playlistFiles() {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("winamp-selftest-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let tracks = ["one", "two"].map(track)

        for ext in ["m3u", "pls"] {
            let url = directory.appendingPathComponent("list.\(ext)")
            do {
                try PlaylistFile.write(tracks, to: url)
            } catch {
                failures.append("cannot write .\(ext): \(error)")
                continue
            }
            let read = PlaylistFile.read(url)
            expect(read.count == 2, ".\(ext) round trip returned \(read.count) entries")
            expect(
                read.first?.lastPathComponent == "one.mp3",
                ".\(ext) round trip lost the path: \(read.first?.path ?? "nil")"
            )
        }

        // Relative entries resolve against the playlist's own directory, which
        // is what lets a playlist move with its music.
        let relative = directory.appendingPathComponent("relative.m3u")
        try? "sub/track.mp3\n".write(to: relative, atomically: true, encoding: .utf8)
        let resolved = PlaylistFile.read(relative)
        expect(
            resolved.first?.path == directory.appendingPathComponent("sub/track.mp3").path,
            "relative entry resolved to \(resolved.first?.path ?? "nil")"
        )
    }

    // MARK: - Window snapping

    private static func windowSnapping() {
        let manager = WindowManager.shared

        // A stationary window, far from any screen edge, to snap against.
        let anchor = SkinWindow(unscaledContentSize: CGSize(width: 275, height: 116))
        anchor.setFrameOrigin(NSPoint(x: 600, y: 500))
        anchor.orderFront(nil)
        manager.register(anchor)
        defer {
            manager.unregister(anchor)
            anchor.orderOut(nil)
        }

        // Every other registered window is excluded throughout. Without this
        // the test depends on wherever the real player's windows happen to have
        // been restored to, which made it pass or fail by luck.
        let others = manager.windows.filter { $0 !== anchor }
        let size = CGSize(width: 275, height: 116)

        // Six pixels below the anchor's bottom edge: inside the threshold, so
        // it should land flush.
        let near = NSRect(
            origin: NSPoint(x: 600, y: anchor.frame.minY - size.height - 6), size: size
        )
        let snapped = manager.snap(near, excluding: others)
        expect(
            abs(snapped.maxY - anchor.frame.minY) < 0.5,
            "did not snap flush below: gap \(anchor.frame.minY - snapped.maxY)"
        )
        expect(abs(snapped.minX - anchor.frame.minX) < 0.5, "did not align sides while stacking")

        // Forty pixels away is outside the threshold and must be left alone.
        let far = NSRect(
            origin: NSPoint(x: 600, y: anchor.frame.minY - size.height - 40), size: size
        )
        let untouched = manager.snap(far, excluding: others)
        expect(untouched.origin == far.origin, "snapped from too far away")

        // A window in the drag group must not snap to itself.
        let selfSnap = manager.snap(near, excluding: others + [anchor])
        expect(selfSnap.origin == near.origin, "snapped to a window in its own group")
    }

    private static func timeFormatting() {
        expect(PlaylistView.timeString(0) == "0:00", "zero")
        expect(PlaylistView.timeString(61) == "1:01", "one minute one")
        expect(PlaylistView.timeString(3600) == "1:00:00", "one hour")
        expect(PlaylistView.timeString(-5) == "0:00", "negative")
    }
}
