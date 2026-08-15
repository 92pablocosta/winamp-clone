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

    /// AppKit would otherwise redraw only the dirty rectangle, and these views
    /// are small enough that partial redraws buy nothing but bugs.
    override var wantsDefaultClipping: Bool { false }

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
