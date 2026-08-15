import AppKit
import WinampSkin

/// Base class for every view that draws skin sprites.
///
/// Flipped, so the view's coordinate space matches the skin's: y grows
/// downward from the top left, the way every coordinate in this project is
/// written. Nothing is ever resampled — sprites land on integer pixels at an
/// integer scale, with interpolation off.
class SpriteView: NSView {
    /// Integer scale factor for double-size mode.
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            needsDisplay = true
        }
    }

    var skin: Skin { SkinStore.shared.current }

    override var isFlipped: Bool { true }

    /// The skin's non-rectangular shape, in skin pixels, or nil for the usual
    /// rectangle. Most skins ship no region.txt at all.
    var regionPath: CGPath? {
        didSet { needsDisplay = true }
    }

    /// Clips drawing to the region. Called at the top of `draw`.
    func clipToRegion() {
        guard let regionPath, let context = NSGraphicsContext.current?.cgContext else { return }
        var transform = CGAffineTransform(scaleX: scale, y: scale)
        guard let scaled = regionPath.copy(using: &transform) else { return }
        context.addPath(scaled)
        context.clip()
    }

    /// Clicks outside the shape belong to whatever is behind the window.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let regionPath else { return super.hitTest(point) }
        let local = convert(point, from: superview)
        let unscaled = CGPoint(x: local.x / scale, y: local.y / scale)
        return regionPath.contains(unscaled) ? super.hitTest(point) : nil
    }

    /// Clipping to the dirty rectangle is left on deliberately. Turning it off
    /// looks harmless on a window this small, but it means every partial
    /// invalidation repaints the whole front panel — and with the visualizer
    /// asking for a frame twenty times a second, that measured at roughly ten
    /// percent of a core.

    /// Converts a rectangle in skin pixels to view coordinates.
    func viewRect(_ rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX * scale, y: rect.minY * scale,
            width: rect.width * scale, height: rect.height * scale
        )
    }

    // MARK: - Blitting

    /// Draws a sprite with its top-left corner at a point in skin pixels.
    func draw(_ sprite: Sprite, at x: Int, _ y: Int) {
        guard let image = skin.image(sprite) else { return }
        draw(image, at: x, y)
    }

    /// Draws an image with its top-left corner at a point in skin pixels.
    func draw(_ image: CGImage, at x: Int, _ y: Int) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let rect = CGRect(
            x: CGFloat(x) * scale,
            y: CGFloat(y) * scale,
            width: CGFloat(image.width) * scale,
            height: CGFloat(image.height) * scale
        )
        context.saveGState()
        // CoreGraphics draws images bottom-up. The view is flipped, so the
        // image has to be flipped back or every sprite lands upside down.
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .none
        context.setShouldAntialias(false)
        context.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
        context.restoreGState()
    }

    /// Draws part of a sheet — used for the slider film strips, where the
    /// visible frame depends on the current value.
    func draw(
        _ file: SkinFile, sourceX: Int, sourceY: Int, width: Int, height: Int, at x: Int, _ y: Int
    ) {
        guard let image = skin.region(file, sourceX, sourceY, width, height) else { return }
        draw(image, at: x, y)
    }

    func fill(_ rect: CGRect, with color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.setFillColor(color.cgColor)
        context.fill(
            CGRect(
                x: rect.minX * scale, y: rect.minY * scale,
                width: rect.width * scale, height: rect.height * scale
            )
        )
    }

    // MARK: - System text

    /// Draws text with a real font, scaled into skin pixels.
    ///
    /// Only the playlist needs this: it is the one part of a classic skin that
    /// names a system font in `pledit.txt` instead of using the bitmap font.
    /// `alignRight` right-aligns within `maxWidth`, which is how durations sit
    /// in the track list.
    func drawString(
        _ text: String,
        at x: Int, _ y: Int,
        font: NSFont,
        color: NSColor,
        maxWidth: Int? = nil,
        alignRight: Bool = false
    ) {
        guard !text.isEmpty else { return }
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let string = NSAttributedString(string: text, attributes: attributes)

        var origin = CGPoint(x: CGFloat(x) * scale, y: CGFloat(y) * scale)
        if let maxWidth {
            let limit = CGFloat(maxWidth) * scale
            if alignRight {
                origin.x += max(0, limit - string.size().width)
            } else if string.size().width > limit {
                // Truncate rather than spill into the next column.
                let truncated = NSMutableAttributedString(attributedString: string)
                while truncated.length > 1, truncated.size().width > limit {
                    truncated.deleteCharacters(in: NSRange(location: truncated.length - 1, length: 1))
                }
                truncated.draw(at: origin)
                return
            }
        }
        string.draw(at: origin)
    }

    /// The font a skin asks for, or a sensible monospace when the skin names
    /// something that does not exist on this machine.
    func playlistFont(size: CGFloat) -> NSFont {
        let scaled = size * scale
        if let name = skin.pleditColors.fontName, let font = NSFont(name: name, size: scaled) {
            return font
        }
        return NSFont.monospacedSystemFont(ofSize: scaled, weight: .regular)
    }

    // MARK: - Hit testing

    /// Converts a mouse event into skin pixels, so hit regions can be written
    /// in the same coordinates as the artwork regardless of scale.
    func skinPoint(for event: NSEvent) -> CGPoint {
        let local = convert(event.locationInWindow, from: nil)
        return CGPoint(x: local.x / scale, y: local.y / scale)
    }
}

extension NSColor {
    convenience init(_ color: SkinColor) {
        self.init(
            srgbRed: CGFloat(color.red) / 255,
            green: CGFloat(color.green) / 255,
            blue: CGFloat(color.blue) / 255,
            alpha: 1
        )
    }
}
