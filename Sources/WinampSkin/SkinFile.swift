import Foundation

/// The bitmap sheets that make up a classic Winamp skin.
///
/// Archive members are matched case-insensitively: skins in the wild ship
/// `MAIN.BMP`, `Main.bmp`, and `main.bmp` interchangeably, sometimes within a
/// single archive.
public enum SkinFile: String, CaseIterable, Sendable {
    // Main window
    case main = "main.bmp"
    case titlebar = "titlebar.bmp"
    case cbuttons = "cbuttons.bmp"
    case shufrep = "shufrep.bmp"
    case posbar = "posbar.bmp"
    case volume = "volume.bmp"
    case balance = "balance.bmp"
    case monoster = "monoster.bmp"
    case playpaus = "playpaus.bmp"
    case numbers = "numbers.bmp"
    case numsEx = "nums_ex.bmp"
    case text = "text.bmp"

    // Equalizer
    case eqmain = "eqmain.bmp"
    case eqEx = "eq_ex.bmp"

    // Playlist
    case pledit = "pledit.bmp"

    // General purpose windows (2.9/5.x)
    case gen = "gen.bmp"
    case genex = "genex.bmp"

    // Optional, rarely present
    case mb = "mb.bmp"
    case video = "video.bmp"
    case avs = "avs.bmp"

    /// Sheets the main player cannot render without. Anything else falls back
    /// to the base skin silently.
    public static let required: [SkinFile] = [
        .main, .titlebar, .cbuttons, .shufrep, .posbar, .volume, .balance,
        .monoster, .playpaus, .numbers, .text, .eqmain, .eqEx, .pledit,
    ]

    /// Nominal sheet size in pixels. Skins may ship smaller sheets; crops are
    /// clamped to the real image bounds at load time rather than trusting this.
    public var nominalSize: (width: Int, height: Int)? {
        switch self {
        case .main: return (275, 116)
        case .titlebar: return (344, 86)
        case .cbuttons: return (136, 36)
        case .shufrep: return (92, 85)
        case .posbar: return (307, 10)
        case .volume: return (68, 433)
        case .balance: return (47, 433)
        case .monoster: return (56, 24)
        // 42, not 48: three 9px status indicators followed by two 3px work
        // indicators. Confirmed against every skin sampled.
        case .playpaus: return (42, 9)
        case .numbers: return (99, 13)
        case .numsEx: return (108, 13)
        case .text: return (155, 18)
        case .eqmain: return (275, 315)
        case .eqEx: return (275, 56)
        case .pledit: return (280, 186)
        case .gen: return (178, 86)
        case .genex: return (112, 59)
        case .mb, .video, .avs: return nil
        }
    }
}

/// The plain-text configuration files that accompany the bitmaps.
public enum SkinConfigFile: String, CaseIterable, Sendable {
    /// Playlist colors and font name.
    case pledit = "pledit.txt"
    /// 24 visualizer colors.
    case viscolor = "viscolor.txt"
    /// Non-rectangular window shapes. Usually absent.
    case region = "region.txt"
}
