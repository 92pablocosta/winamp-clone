import AppKit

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
