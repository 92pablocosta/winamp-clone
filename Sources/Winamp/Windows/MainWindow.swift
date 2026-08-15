import AppKit
import WinampSkin

/// The main player window.
@MainActor
final class MainWindow: SkinWindow {
    let playerView = MainWindowView()

    var state: PlayerDisplayState {
        get { playerView.state }
        set { playerView.state = newValue }
    }

    private let player: Player

    init(player: Player) {
        self.player = player
        super.init(unscaledContentSize: ClassicGeometry.mainSize)

        // Dragging is restricted to the title bar, the way Winamp does it —
        // the rest of the front panel is controls.
        isMovableByWindowBackground = false

        playerView.frame = NSRect(origin: .zero, size: ClassicGeometry.mainSize)
        playerView.autoresizingMask = [.width, .height]
        contentView = playerView

        // The title bar has a focused and an unfocused sprite, so the window
        // has to redraw when focus moves.
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(
                forName: name, object: self, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.playerView.needsDisplay = true
                }
            }
        }

        SkinStore.shared.onChange = { [weak self] in
            self?.playerView.needsDisplay = true
        }

        connectPlayer()
        applyRegion()
    }

    // MARK: - Wiring

    private func connectPlayer() {
        player.onStateChange = { [weak self] state in
            self?.playerView.state = state
        }
        playerView.state = player.state

        playerView.onFilesDropped = { [weak self] urls in
            self?.player.open(urls: urls)
        }

        playerView.onSliderChanged = { [weak self] control, value in
            guard let self else { return }
            switch control {
            case .volume: self.player.setVolume(value)
            case .balance: self.player.setBalance(value)
            case .position: self.player.seek(toFraction: value)
            default: break
            }
        }

        playerView.onControlActivated = { [weak self] control in
            guard let self else { return }
            switch control {
            case .previous: self.player.previous()
            case .play: self.player.play()
            case .pause: self.player.pause()
            case .stop: self.player.stop()
            case .next: self.player.next()
            case .eject: self.openFiles()
            case .shuffle: self.player.toggleShuffle()
            case .repeats: self.player.toggleRepeat()
            case .timeDisplay: self.player.toggleTimeMode()
            case .equalizer, .playlist, .visualizer, .about:
                break  // Phases 6 through 9.
            default: break
            }
        }
    }

    private func openFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio]
        panel.prompt = "Play"
        panel.begin { [weak self] response in
            guard response == .OK, let self, !panel.urls.isEmpty else { return }
            self.player.open(urls: panel.urls, replacingPlaylist: true)
        }
    }

    override var skinScale: CGFloat {
        didSet { playerView.scale = skinScale }
    }

    /// Applies the skin's `region.txt` shape, when it has one. Most skins do
    /// not, in which case the window stays a plain rectangle.
    private func applyRegion() {
        let polygons = SkinStore.shared.current.region.polygons(for: .normal)
        guard !polygons.isEmpty else { return }
        // Region support is finished in Phase 9 along with the rest of the
        // window system; the shape is parsed and available here already.
        _ = polygons
    }
}
