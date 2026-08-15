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

    init() {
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

        applyRegion()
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
