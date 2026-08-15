import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: MainWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = MainWindow()

        // Phase 3 renders a static front panel. Phase 4 replaces these values
        // with the audio engine's.
        var state = PlayerDisplayState()
        state.title = "winamp 0.1 - macos"
        state.bitrate = 192
        state.sampleRate = 44100
        state.duration = 218
        state.elapsed = 67
        state.status = .playing
        state.position = 67.0 / 218.0
        window.state = state

        positionForFirstLaunch(window)
        window.makeKeyAndOrderFront(nil)
        mainWindow = window

        // `--render <path>` draws the window offscreen and exits. Screen
        // capture needs a Screen Recording grant and captures whatever happens
        // to be on top; this renders the view code itself, which is what a
        // coordinate check actually wants to inspect.
        if let path = Self.renderPath() {
            renderToFile(window, path: path)
            NSApp.terminate(nil)
        }
    }

    private static func renderPath() -> String? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--render"), flag + 1 < arguments.count else {
            return nil
        }
        return arguments[flag + 1]
    }

    private func renderToFile(_ window: MainWindow, path: String) {
        let view = window.playerView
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
