import Foundation

/// The default skin's colour scheme, in one place so the whole look can be
/// retuned by editing this file and re-running the generator.
///
/// Charcoal body, recessed black displays, green phosphor readouts — the
/// language of a late-nineties software player, drawn from scratch.
enum Palette {
    // Window body
    static let body = RGB(0x30, 0x34, 0x38)
    static let bodyLight = RGB(0x54, 0x5A, 0x60)
    static let bodyDark = RGB(0x14, 0x16, 0x18)
    static let bodyShadow = RGB(0x22, 0x25, 0x28)

    // Recessed display panels
    static let display = RGB(0x08, 0x0A, 0x0B)
    static let displayEdge = RGB(0x0F, 0x12, 0x14)

    // Green phosphor readouts
    static let led = RGB(0x22, 0xE8, 0x5C)
    static let ledDim = RGB(0x10, 0x5C, 0x2A)
    static let ledBright = RGB(0x86, 0xFF, 0xA8)

    // Title bars
    static let titleActive = RGB(0x3E, 0x62, 0x8C)
    static let titleActiveLight = RGB(0x62, 0x8E, 0xC0)
    static let titleInactive = RGB(0x33, 0x38, 0x3D)
    static let titleInactiveLight = RGB(0x4C, 0x53, 0x5A)
    static let titleText = RGB(0xD8, 0xE4, 0xF0)

    // Buttons
    static let button = RGB(0x3A, 0x3F, 0x45)
    static let buttonPressed = RGB(0x24, 0x28, 0x2C)
    static let buttonGlyph = RGB(0xC8, 0xD2, 0xDC)
    static let buttonGlyphPressed = RGB(0x9A, 0xA4, 0xAE)

    // Sliders
    static let trough = RGB(0x1A, 0x1D, 0x20)
    static let thumb = RGB(0x6A, 0x72, 0x7A)
    static let thumbPressed = RGB(0x88, 0x92, 0x9C)

    // Indicator lamps
    static let lampOn = RGB(0x22, 0xE8, 0x5C)
    static let lampOff = RGB(0x1C, 0x28, 0x20)

    // Equalizer band gradient, bottom of the slider to the top
    static let eqLow = RGB(0x1C, 0xC8, 0x50)
    static let eqMid = RGB(0xD8, 0xD0, 0x30)
    static let eqHigh = RGB(0xE0, 0x48, 0x38)

    // Playlist
    static let playlistBackground = RGB(0x00, 0x00, 0x00)
    static let playlistText = RGB(0x22, 0xE8, 0x5C)
    static let playlistCurrent = RGB(0xFF, 0xFF, 0xFF)
    static let playlistSelection = RGB(0x1E, 0x2E, 0x62)
}
