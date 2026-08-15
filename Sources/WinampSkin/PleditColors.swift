import Foundation

/// Playlist appearance from `pledit.txt`.
///
/// The playlist is the one part of a classic skin that does not use a bitmap
/// font: it names a real system font and a handful of colours instead.
public struct PleditColors: Sendable, Equatable {
    /// Track text.
    public let normal: SkinColor
    /// The track that is playing.
    public let current: SkinColor
    /// The list background.
    public let normalBackground: SkinColor
    /// The highlight behind selected rows.
    public let selectedBackground: SkinColor
    /// Mini-browser foreground and background, used by the playlist's info bar.
    public let miniBrowserForeground: SkinColor
    public let miniBrowserBackground: SkinColor
    /// Font family named by the skin. Rarely present on a Mac, so the caller
    /// falls back when it cannot be resolved.
    public let fontName: String?

    public init(
        normal: SkinColor,
        current: SkinColor,
        normalBackground: SkinColor,
        selectedBackground: SkinColor,
        miniBrowserForeground: SkinColor,
        miniBrowserBackground: SkinColor,
        fontName: String?
    ) {
        self.normal = normal
        self.current = current
        self.normalBackground = normalBackground
        self.selectedBackground = selectedBackground
        self.miniBrowserForeground = miniBrowserForeground
        self.miniBrowserBackground = miniBrowserBackground
        self.fontName = fontName
    }

    public init(parsing text: String) {
        let ini = INIFile(text)

        func color(_ key: String, _ fallback: SkinColor) -> SkinColor {
            guard let raw = ini.valueAnywhere(key, preferring: "text") else { return fallback }
            return SkinColor(hex: raw) ?? fallback
        }

        let defaults = Self.default
        self.normal = color("Normal", defaults.normal)
        self.current = color("Current", defaults.current)
        self.normalBackground = color("NormalBG", defaults.normalBackground)
        self.selectedBackground = color("SelectedBG", defaults.selectedBackground)
        self.miniBrowserForeground = color("mbFG", defaults.miniBrowserForeground)
        self.miniBrowserBackground = color("mbBG", defaults.miniBrowserBackground)

        let font = ini.valueAnywhere("Font", preferring: "text")?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.fontName = (font?.isEmpty == false) ? font : nil
    }

    public static let `default` = PleditColors(
        normal: SkinColor(0, 255, 0),
        current: SkinColor(255, 255, 255),
        normalBackground: SkinColor(0, 0, 0),
        selectedBackground: SkinColor(0, 0, 198),
        miniBrowserForeground: SkinColor(0, 255, 0),
        miniBrowserBackground: SkinColor(0, 0, 0),
        fontName: nil
    )
}
