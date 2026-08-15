import Foundation
import WinampSkin

/// Where every widget sits in the 275x116 main window, in skin pixels from the
/// top left.
///
/// These are the numbers fidelity rests on. They are verified by eye against a
/// reference at 1x, not assumed.
enum MainLayout {
    static let titleBar = CGPoint(x: 0, y: 0)
    static let clutterBar = CGPoint(x: 10, y: 22)
    static let statusIndicator = CGPoint(x: 24, y: 28)
    static let workIndicator = CGPoint(x: 36, y: 28)

    /// The time readout: a sign cell followed by four digits, with a wider gap
    /// in the middle where the colon is painted into the background. The five
    /// cells span 36...99, which is the 63px the display recess allows.
    static let timeSign = CGPoint(x: 36, y: 26)
    static let timeDigitX: [Int] = [48, 60, 78, 90]
    static let timeY = 26

    static let visualizer = CGRect(x: 24, y: 43, width: 76, height: 16)
    static let songTitle = CGRect(x: 111, y: 27, width: 154, height: 6)
    static let bitrate = CGPoint(x: 111, y: 43)
    static let sampleRate = CGPoint(x: 156, y: 43)

    /// Winamp draws these as "mono stereo", left to right, even though the
    /// sheet stores stereo first.
    static let mono = CGPoint(x: 212, y: 41)
    static let stereo = CGPoint(x: 239, y: 41)

    static let volume = CGRect(x: 107, y: 57, width: 68, height: 13)
    static let balance = CGRect(x: 177, y: 57, width: 38, height: 13)

    static let equalizerButton = CGPoint(x: 219, y: 58)
    static let playlistButton = CGPoint(x: 242, y: 58)

    static let positionBar = CGRect(x: 16, y: 72, width: 248, height: 10)
    /// The thumb travels the width of the bar minus its own width.
    static let positionThumbWidth = 29

    static let previousButton = CGPoint(x: 16, y: 88)
    static let playButton = CGPoint(x: 39, y: 88)
    static let pauseButton = CGPoint(x: 62, y: 88)
    static let stopButton = CGPoint(x: 85, y: 88)
    static let nextButton = CGPoint(x: 108, y: 88)
    static let ejectButton = CGPoint(x: 136, y: 89)

    static let shuffleButton = CGPoint(x: 164, y: 89)
    static let repeatButton = CGPoint(x: 210, y: 89)

    /// The corner that opens the about box.
    static let aboutRegion = CGRect(x: 247, y: 88, width: 20, height: 18)

    /// Both slider strips are 28 frames of 15 rows.
    static let sliderFrameCount = 28
    static let sliderFrameHeight = 15
}

extension Sprite {
    /// The digit sprites, in order, for the plain and extended number sheets.
    static func digit(_ value: Int, extended: Bool) -> Sprite? {
        let plain: [Sprite] = [
            .digit0, .digit1, .digit2, .digit3, .digit4,
            .digit5, .digit6, .digit7, .digit8, .digit9,
        ]
        let wide: [Sprite] = [
            .digit0Ex, .digit1Ex, .digit2Ex, .digit3Ex, .digit4Ex,
            .digit5Ex, .digit6Ex, .digit7Ex, .digit8Ex, .digit9Ex,
        ]
        guard (0...9).contains(value) else { return nil }
        return extended ? wide[value] : plain[value]
    }
}
