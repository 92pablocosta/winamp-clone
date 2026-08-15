import CoreGraphics
import Foundation

/// A loaded skin.
///
/// Immutable by design: changing skins replaces this wholesale and triggers a
/// full redraw. Nothing mutates a skin in place.
public struct Skin {
    public let name: String

    /// Decoded sheets, keyed by the file they came from.
    public let sheets: [SkinFile: CGImage]

    /// Every sprite the atlas defines that could actually be cut, already
    /// cropped. Cropping a `CGImage` shares pixels rather than copying them, so
    /// doing this eagerly costs almost nothing.
    public let sprites: [Sprite: CGImage]

    public let visColors: VisColors
    public let pleditColors: PleditColors
    public let region: SkinRegion

    /// Everything that went wrong without being fatal: missing sheets, bad
    /// CRCs, sprites that fell outside their sheet.
    public let warnings: [String]

    public init(
        name: String,
        sheets: [SkinFile: CGImage],
        sprites: [Sprite: CGImage],
        visColors: VisColors,
        pleditColors: PleditColors,
        region: SkinRegion,
        warnings: [String]
    ) {
        self.name = name
        self.sheets = sheets
        self.sprites = sprites
        self.visColors = visColors
        self.pleditColors = pleditColors
        self.region = region
        self.warnings = warnings
    }

    public func image(_ sprite: Sprite) -> CGImage? {
        sprites[sprite]
    }

    /// An arbitrary rectangle out of a sheet, for the sprites that are really
    /// film strips: the volume and balance sliders are 28 stacked frames, and
    /// the equalizer band background is read at a different offset per position.
    public func region(_ file: SkinFile, _ x: Int, _ y: Int, _ width: Int, _ height: Int) -> CGImage? {
        guard let sheet = sheets[file] else { return nil }
        return Skin.crop(sheet, to: SpriteRect(file, x, y, width, height))
    }

    /// A glyph from the bitmap font in `text.bmp`.
    ///
    /// Unknown characters fall back to a space, which is what Winamp does
    /// rather than leaving a hole in the marquee.
    public func glyph(_ character: Character) -> CGImage? {
        guard let sheet = sheets[.text] else { return nil }
        let folded = Character(character.lowercased())
        let cell = BitmapFontTable.glyphs[folded] ?? BitmapFontTable.glyphs[" "]
        guard let cell else { return nil }
        let rect = CGRect(
            x: cell.column * BitmapFontTable.cellWidth,
            y: cell.row * BitmapFontTable.cellHeight,
            width: BitmapFontTable.cellWidth,
            height: BitmapFontTable.cellHeight
        )
        return sheet.cropping(to: rect)
    }

    /// Crops a sprite out of a sheet, clamped to what the sheet actually
    /// contains. Skins ship sheets shorter than spec often enough that a crop
    /// running off the edge has to be survivable.
    static func crop(_ sheet: CGImage, to rect: SpriteRect) -> CGImage? {
        let bounds = CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height)
        let wanted = CGRect(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
        let clamped = wanted.intersection(bounds)
        guard !clamped.isNull, clamped.width >= 1, clamped.height >= 1 else { return nil }
        return sheet.cropping(to: clamped)
    }
}
