import AppKit
import WinampSkin

/// Everything the main window displays. Phase 4 drives this from the audio
/// engine; until then it holds whatever the app sets.
struct PlayerDisplayState {
    enum Status {
        case stopped, playing, paused
    }

    var status: Status = .stopped
    var elapsed: TimeInterval = 0
    var duration: TimeInterval = 0
    var showRemainingTime = false

    var title = "winamp"
    var bitrate: Int?
    var sampleRate: Int?
    var isStereo = true

    /// 0...1
    var volume: Double = 0.78
    /// -1...1, zero being centred
    var balance: Double = 0
    /// 0...1
    var position: Double = 0

    var shuffle = false
    var repeats = false
    var equalizerVisible = false
    var playlistVisible = false

    /// How far the marquee has scrolled, in pixels.
    var titleOffset = 0
}

/// The main window's single view. Winamp's front panel is small enough that one
/// view drawing everything is simpler and faster than a tree of subviews, and
/// it keeps every coordinate in one place.
final class MainWindowView: SpriteView {
    var state = PlayerDisplayState() {
        didSet { needsDisplay = true }
    }

    /// Which control is currently held down, so it can be drawn depressed.
    var pressedControl: Control?

    enum Control: Equatable {
        case previous, play, pause, stop, next, eject
        case shuffle, repeats, equalizer, playlist
        case position, volume, balance
        case timeDisplay, visualizer, about
    }

    override func draw(_ dirtyRect: NSRect) {
        drawBackground()
        drawTitleBar()
        drawTimeDisplay()
        drawTrackInfo()
        drawIndicators()
        drawSliders()
        drawToggles()
        drawPositionBar()
        drawTransport()
    }

    // MARK: - Layers

    private func drawBackground() {
        draw(.mainWindowBackground, at: 0, 0)
        draw(.mainClutterBarBackground, at: Int(MainLayout.clutterBar.x), Int(MainLayout.clutterBar.y))
    }

    private func drawTitleBar() {
        let focused = window?.isKeyWindow ?? false
        draw(focused ? .mainTitleBarSelected : .mainTitleBar, at: 0, 0)
    }

    private func drawTimeDisplay() {
        let total = max(0, state.duration)
        let elapsed = max(0, min(state.elapsed, total == 0 ? state.elapsed : total))
        let shown = state.showRemainingTime && total > 0 ? total - elapsed : elapsed

        let minutes = min(99, Int(shown) / 60)
        let seconds = Int(shown) % 60
        let digits = [minutes / 10, minutes % 10, seconds / 10, seconds % 10]

        // Prefer nums_ex.bmp when the skin has it: it carries a real minus sign
        // and a real blank instead of borrowing segments from other cells.
        let extended = skin.sheets[.numsEx] != nil

        for (index, x) in MainLayout.timeDigitX.enumerated() {
            guard let sprite = Sprite.digit(digits[index], extended: extended) else { continue }
            draw(sprite, at: x, MainLayout.timeY)
        }

        if state.showRemainingTime && total > 0 {
            if extended {
                draw(.minusSignEx, at: Int(MainLayout.timeSign.x), MainLayout.timeY)
            } else {
                // The plain sheet stores the minus as a five-pixel rule that is
                // stamped onto the sign cell.
                draw(.minusSign, at: Int(MainLayout.timeSign.x) + 1, MainLayout.timeY + 6)
            }
        } else if extended {
            draw(.noMinusSignEx, at: Int(MainLayout.timeSign.x), MainLayout.timeY)
        }
    }

    private func drawTrackInfo() {
        drawText(state.title, at: Int(MainLayout.songTitle.minX), Int(MainLayout.songTitle.minY))

        if let bitrate {
            drawText(bitrate, at: Int(MainLayout.bitrate.x), Int(MainLayout.bitrate.y))
        }
        if let sampleRate {
            drawText(sampleRate, at: Int(MainLayout.sampleRate.x), Int(MainLayout.sampleRate.y))
        }
    }

    private var bitrate: String? {
        state.bitrate.map { String(format: "%3d", min(999, $0)) }
    }

    private var sampleRate: String? {
        state.sampleRate.map { String(format: "%2d", min(99, $0 / 1000)) }
    }

    private func drawIndicators() {
        switch state.status {
        case .playing: draw(.mainPlayingIndicator, at: Int(MainLayout.statusIndicator.x), Int(MainLayout.statusIndicator.y))
        case .paused: draw(.mainPausedIndicator, at: Int(MainLayout.statusIndicator.x), Int(MainLayout.statusIndicator.y))
        case .stopped: draw(.mainStoppedIndicator, at: Int(MainLayout.statusIndicator.x), Int(MainLayout.statusIndicator.y))
        }

        let playing = state.status != .stopped
        draw(
            state.isStereo && playing ? .mainStereoSelected : .mainStereo,
            at: Int(MainLayout.stereo.x), Int(MainLayout.stereo.y)
        )
        draw(
            !state.isStereo && playing ? .mainMonoSelected : .mainMono,
            at: Int(MainLayout.mono.x), Int(MainLayout.mono.y)
        )
    }

    private func drawSliders() {
        // Both sliders are film strips: 28 frames of 15 rows, of which the top
        // 13 are shown.
        let volumeFrame = frameIndex(for: state.volume)
        draw(
            .volume,
            sourceX: 0, sourceY: volumeFrame * MainLayout.sliderFrameHeight,
            width: 68, height: 13,
            at: Int(MainLayout.volume.minX), Int(MainLayout.volume.minY)
        )
        let volumeThumb: Sprite = pressedControl == .volume ? .mainVolumeThumbSelected : .mainVolumeThumb
        let volumeTravel = Int(MainLayout.volume.width) - 14
        draw(
            volumeThumb,
            at: Int(MainLayout.volume.minX) + Int(state.volume * Double(volumeTravel)),
            Int(MainLayout.volume.minY) + 1
        )

        // Balance frames are indexed by distance from centre, not by position.
        let balanceFrame = frameIndex(for: abs(state.balance))
        draw(
            .balance,
            sourceX: 9, sourceY: balanceFrame * MainLayout.sliderFrameHeight,
            width: 38, height: 13,
            at: Int(MainLayout.balance.minX), Int(MainLayout.balance.minY)
        )
        let balanceThumb: Sprite = pressedControl == .balance ? .mainBalanceThumbActive : .mainBalanceThumb
        let balanceTravel = Int(MainLayout.balance.width) - 14
        let balanceOffset = Int((state.balance + 1) / 2 * Double(balanceTravel))
        draw(
            balanceThumb,
            at: Int(MainLayout.balance.minX) + balanceOffset,
            Int(MainLayout.balance.minY) + 1
        )
    }

    private func frameIndex(for value: Double) -> Int {
        let clamped = max(0, min(1, value))
        return min(
            MainLayout.sliderFrameCount - 1,
            Int((clamped * Double(MainLayout.sliderFrameCount - 1)).rounded())
        )
    }

    private func drawToggles() {
        let equalizer: Sprite =
            pressedControl == .equalizer
            ? (state.equalizerVisible ? .mainEqButtonDepressedSelected : .mainEqButtonDepressed)
            : (state.equalizerVisible ? .mainEqButtonSelected : .mainEqButton)
        draw(equalizer, at: Int(MainLayout.equalizerButton.x), Int(MainLayout.equalizerButton.y))

        let playlist: Sprite =
            pressedControl == .playlist
            ? (state.playlistVisible ? .mainPlaylistButtonDepressedSelected : .mainPlaylistButtonDepressed)
            : (state.playlistVisible ? .mainPlaylistButtonSelected : .mainPlaylistButton)
        draw(playlist, at: Int(MainLayout.playlistButton.x), Int(MainLayout.playlistButton.y))

        let shuffle: Sprite =
            pressedControl == .shuffle
            ? (state.shuffle ? .mainShuffleButtonSelectedDepressed : .mainShuffleButtonDepressed)
            : (state.shuffle ? .mainShuffleButtonSelected : .mainShuffleButton)
        draw(shuffle, at: Int(MainLayout.shuffleButton.x), Int(MainLayout.shuffleButton.y))

        let repeats: Sprite =
            pressedControl == .repeats
            ? (state.repeats ? .mainRepeatButtonSelectedDepressed : .mainRepeatButtonDepressed)
            : (state.repeats ? .mainRepeatButtonSelected : .mainRepeatButton)
        draw(repeats, at: Int(MainLayout.repeatButton.x), Int(MainLayout.repeatButton.y))
    }

    private func drawPositionBar() {
        // Winamp hides the position bar entirely when nothing is loaded.
        guard state.duration > 0 || state.status != .stopped else { return }
        draw(.mainPositionSliderBackground, at: Int(MainLayout.positionBar.minX), Int(MainLayout.positionBar.minY))

        let travel = Int(MainLayout.positionBar.width) - MainLayout.positionThumbWidth
        let thumb: Sprite =
            pressedControl == .position ? .mainPositionSliderThumbSelected : .mainPositionSliderThumb
        draw(
            thumb,
            at: Int(MainLayout.positionBar.minX) + Int(max(0, min(1, state.position)) * Double(travel)),
            Int(MainLayout.positionBar.minY)
        )
    }

    private func drawTransport() {
        let buttons: [(Control, Sprite, Sprite, CGPoint)] = [
            (.previous, .mainPreviousButton, .mainPreviousButtonActive, MainLayout.previousButton),
            (.play, .mainPlayButton, .mainPlayButtonActive, MainLayout.playButton),
            (.pause, .mainPauseButton, .mainPauseButtonActive, MainLayout.pauseButton),
            (.stop, .mainStopButton, .mainStopButtonActive, MainLayout.stopButton),
            (.next, .mainNextButton, .mainNextButtonActive, MainLayout.nextButton),
            (.eject, .mainEjectButton, .mainEjectButtonActive, MainLayout.ejectButton),
        ]
        for (control, normal, active, origin) in buttons {
            draw(pressedControl == control ? active : normal, at: Int(origin.x), Int(origin.y))
        }
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        let point = skinPoint(for: event)
        // Only the title bar drags the window; everywhere else is a control.
        if point.y < ClassicGeometry.titleBarHeight {
            window?.performDrag(with: event)
            return
        }
        super.mouseDown(with: event)
    }

    // MARK: - Bitmap text

    /// Draws a string in the skin's bitmap font. Cells are five pixels wide and
    /// butt straight up against each other; there is no tracking.
    private func drawText(_ text: String, at x: Int, _ y: Int, maxWidth: Int? = nil) {
        var cursor = x
        let limit = maxWidth.map { x + $0 }
        for character in text {
            if let limit, cursor + BitmapFontTable.cellWidth > limit { break }
            if let glyph = skin.glyph(character) {
                draw(glyph, at: cursor, y)
            }
            cursor += BitmapFontTable.cellWidth
        }
    }
}
