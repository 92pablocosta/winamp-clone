import Foundation

/// Fixed geometry of the classic Winamp windows, in skin pixels.
///
/// These are not suggestions. Every window is laid out at these exact sizes and
/// scaled by an integer factor for double-size mode; nothing here is resizable
/// except the playlist, and that only in whole steps.
public enum ClassicGeometry {
    public static let mainSize = CGSize(width: 275, height: 116)
    public static let equalizerSize = CGSize(width: 275, height: 116)

    /// The playlist starts at the same footprint as the main window and grows
    /// only in whole tiles.
    public static let playlistMinSize = CGSize(width: 275, height: 116)
    public static let playlistStepX: CGFloat = 25
    public static let playlistStepY: CGFloat = 29

    /// Windowshade height, shared by the main, equalizer, and playlist windows.
    public static let shadeHeight: CGFloat = 14

    /// The title bar, and therefore the drag region, of an unshaded window.
    public static let titleBarHeight: CGFloat = 14

    /// How close two window edges must be before they snap together.
    public static let snapThreshold: CGFloat = 10

    /// Integer scale factors offered by double-size mode.
    public static let scaleFactors: [CGFloat] = [1, 2]
}
