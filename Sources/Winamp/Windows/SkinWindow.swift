import AppKit
import WinampSkin

/// Base class for every Winamp window.
///
/// Winamp's windows were real OS windows, and so are these: borderless,
/// transparent, and shaped by the skin rather than by the system. Snapping
/// between them is handled by `WindowManager` moving sibling frames, never by
/// nesting views.
class SkinWindow: NSWindow {
    /// Integer scale factor. Double-size mode sets this to 2 on every window at
    /// once; the content view multiplies both drawing and hit-testing by it.
    var skinScale: CGFloat = 1 {
        didSet {
            guard skinScale != oldValue else { return }
            applyContentSize(unscaledContentSize)
        }
    }

    /// Window size in skin pixels, before `skinScale` is applied.
    private(set) var unscaledContentSize: CGSize

    init(unscaledContentSize size: CGSize) {
        self.unscaledContentSize = size
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        // Skin pixels are skin pixels. Never let AppKit resample the content
        // to fit a Retina backing store on its own terms.
        contentView?.wantsLayer = false
    }

    // Borderless windows refuse key and main status unless we say otherwise,
    // which would leave the app unable to receive keyboard input.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Which region.txt section applies to this window in its current state.
    var regionWindow: SkinRegion.Window? { nil }

    /// Rebuilds the window's shape from the current skin. A skin without a
    /// region.txt leaves every window rectangular, which is the normal case.
    func refreshRegion() {
        guard let view = contentView as? SpriteView else { return }
        guard let which = regionWindow else {
            view.regionPath = nil
            return
        }
        let polygons = SkinStore.shared.current.region.polygons(for: which)
        guard !polygons.isEmpty else {
            view.regionPath = nil
            return
        }
        let path = CGMutablePath()
        for polygon in polygons {
            guard let first = polygon.points.first else { continue }
            path.move(to: first)
            for point in polygon.points.dropFirst() { path.addLine(to: point) }
            path.closeSubpath()
        }
        view.regionPath = path
    }

    /// Identifies this window in saved state. Subclasses override it.
    var persistenceKey: String { "window" }

    /// Windowshade collapses a window to its title bar.
    private(set) var isShaded = false
    /// The height to return to when unshading.
    private var unshadedHeight: CGFloat = 0

    /// Height when shaded. All three classic windows collapse to 14 pixels.
    var shadedHeight: CGFloat { ClassicGeometry.shadeHeight }

    func setShaded(_ shaded: Bool) {
        guard shaded != isShaded else { return }
        if shaded {
            unshadedHeight = unscaledContentSize.height
            isShaded = true
            applyContentSize(CGSize(width: unscaledContentSize.width, height: shadedHeight))
            refreshRegion()
        } else {
            isShaded = false
            let height = unshadedHeight > 0 ? unshadedHeight : ClassicGeometry.mainSize.height
            applyContentSize(CGSize(width: unscaledContentSize.width, height: height))
            refreshRegion()
        }
        contentView?.needsDisplay = true
    }

    func toggleShaded() {
        setShaded(!isShaded)
    }

    /// Starts a managed drag, so the window snaps to its neighbours and takes
    /// any docked group with it. `performDrag` cannot do this: it gives no
    /// chance to adjust the position mid-drag.
    func beginManagedDrag(with event: NSEvent) {
        WindowManager.shared.drag(self, startingWith: event)
    }

    /// Resize in skin pixels, keeping the top-left corner fixed the way Winamp
    /// does rather than the bottom-left corner the way AppKit does.
    func applyContentSize(_ size: CGSize) {
        unscaledContentSize = size
        let scaled = CGSize(width: size.width * skinScale, height: size.height * skinScale)
        let top = frame.maxY
        var newFrame = frame
        newFrame.size = scaled
        newFrame.origin.y = top - scaled.height
        setFrame(newFrame, display: true)
    }
}
