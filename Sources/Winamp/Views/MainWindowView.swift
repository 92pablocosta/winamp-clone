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

    /// Audio files or folders were dropped on the window.
    var onFilesDropped: (([URL]) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self]) ? .copy : []
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard
            let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
            !urls.isEmpty
        else { return false }
        onFilesDropped?(urls)
        return true
    }

    /// Which control is currently held down, so it can be drawn depressed.
    var pressedControl: Control?

    enum Control: Equatable {
        case previous, play, pause, stop, next, eject
        case shuffle, repeats, equalizer, playlist
        case position, volume, balance
        case timeDisplay, visualizer, about
        /// The five letters down the left edge: options, always on top, file
        /// info, double size, visualization.
        case clutterOptions, clutterAlwaysOnTop, clutterInfo, clutterDoubleSize, clutterVisualization
        /// Title bar, right-hand side.
        case minimize, shade, close
    }

    // MARK: - Visualizer

    enum VisualizerMode: CaseIterable {
        case analyzer, oscilloscope, off

        var next: VisualizerMode {
            let all = VisualizerMode.allCases
            let index = all.firstIndex(of: self) ?? 0
            return all[(index + 1) % all.count]
        }
    }

    var visualizerMode: VisualizerMode = .analyzer
    var analyzer: SpectrumAnalyzer?

    private var bars = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)
    private var waveform = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)
    /// Peak markers, in bar units, with their own fall rate.
    private var peaks = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)

    /// Pulls a fresh frame and redraws just the visualizer.
    func stepVisualizer() {
        guard visualizerMode != .off, let analyzer else { return }
        analyzer.snapshot(into: &bars, waveform: &waveform)
        for index in peaks.indices {
            // The peak dot falls slowly and is pushed back up by any bar that
            // reaches it.
            peaks[index] = max(bars[index], peaks[index] - 0.015)
        }
        setNeedsDisplay(
            NSRect(
                x: MainLayout.visualizer.minX * scale,
                y: MainLayout.visualizer.minY * scale,
                width: MainLayout.visualizer.width * scale,
                height: MainLayout.visualizer.height * scale
            )
        )
    }

    private func drawVisualizer() {
        guard visualizerMode != .off else { return }

        let frame = MainLayout.visualizer
        let colors = skin.visColors
        let height = Int(frame.height)
        let originX = Int(frame.minX)
        let originY = Int(frame.minY)

        fill(frame, with: NSColor(colors.background))

        switch visualizerMode {
        case .analyzer:
            let gradient = Array(colors.analyzerGradient)
            for bar in 0..<min(SpectrumAnalyzer.barCount, Int(frame.width)) {
                let magnitude = max(0, min(1, bars[bar]))
                let lit = Int((magnitude * Float(height)).rounded())
                for row in 0..<lit {
                    // Gradient index runs bottom to top of the bar's full range.
                    let shade = min(gradient.count - 1, row * gradient.count / height)
                    fill(
                        CGRect(x: originX + bar, y: originY + height - 1 - row, width: 1, height: 1),
                        with: NSColor(gradient[shade])
                    )
                }
                let peak = Int((max(0, min(1, peaks[bar])) * Float(height)).rounded())
                if peak > 0 {
                    fill(
                        CGRect(x: originX + bar, y: originY + height - peak, width: 1, height: 1),
                        with: NSColor(colors.analyzerPeak)
                    )
                }
            }

        case .oscilloscope:
            let shades = Array(colors.oscilloscope)
            let middle = Float(height) / 2
            for column in 0..<min(SpectrumAnalyzer.barCount, Int(frame.width)) {
                let sample = max(-1, min(1, waveform[column]))
                let offset = sample * middle
                let row = Int((middle - offset).rounded())
                let clamped = max(0, min(height - 1, row))
                // Brighter towards the centre line, the way the original traced.
                let distance = abs(Double(clamped) - Double(middle)) / Double(middle)
                let shade = shades[min(shades.count - 1, Int(distance * Double(shades.count)))]
                fill(
                    CGRect(x: originX + column, y: originY + clamped, width: 1, height: 1),
                    with: NSColor(shade)
                )
            }

        case .off:
            break
        }
    }

    private var isShaded: Bool { (window as? SkinWindow)?.isShaded ?? false }

    override func draw(_ dirtyRect: NSRect) {
        clipToRegion()
        if isShaded {
            drawShaded()
            return
        }
        drawBackground()
        drawTitleBar()
        drawTimeDisplay()
        drawVisualizer()
        drawTrackInfo()
        drawIndicators()
        drawSliders()
        drawToggles()
        drawPositionBar()
        drawTransport()
    }

    /// Windowshade: the title bar alone, with the time still readable.
    private func drawShaded() {
        let focused = window?.isKeyWindow ?? false
        draw(focused ? .mainShadeBackgroundSelected : .mainShadeBackground, at: 0, 0)
        draw(focused ? .mainShadeButtonSelected : .mainShadeButton, at: 254, 3)
        draw(.mainCloseButton, at: 264, 3)

        // The elapsed time, in the bitmap font rather than the digit sheet:
        // the digits are 13 tall and the whole window is 14.
        let shown = state.showRemainingTime && state.duration > 0
            ? state.duration - state.elapsed
            : state.elapsed
        let minutes = min(99, Int(max(0, shown)) / 60)
        let seconds = Int(max(0, shown)) % 60
        drawText(String(format: "%02d:%02d", minutes, seconds), at: 130, 4)
    }

    // MARK: - Layers

    private func drawBackground() {
        draw(.mainWindowBackground, at: 0, 0)
        draw(.mainClutterBarBackground, at: Int(MainLayout.clutterBar.x), Int(MainLayout.clutterBar.y))
    }

    private func drawTitleBar() {
        let focused = window?.isKeyWindow ?? false
        draw(focused ? .mainTitleBarSelected : .mainTitleBar, at: 0, 0)

        draw(pressedControl == .minimize ? .mainMinimizeButtonDepressed : .mainMinimizeButton, at: 244, 3)
        draw(pressedControl == .shade ? .mainShadeButtonDepressed : .mainShadeButton, at: 254, 3)
        draw(pressedControl == .close ? .mainCloseButtonDepressed : .mainCloseButton, at: 264, 3)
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
        drawMarquee(state.title, in: MainLayout.songTitle)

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

    /// A button was clicked and released inside its own bounds.
    var onControlActivated: ((Control) -> Void)?
    /// A slider was dragged to a new value: 0...1 for volume and position,
    /// -1...1 for balance.
    var onSliderChanged: ((Control, Double) -> Void)?

    /// Hit regions, in skin pixels. Order matters only where regions touch.
    private static let regions: [(Control, CGRect)] = [
        (.previous, CGRect(x: 16, y: 88, width: 23, height: 18)),
        (.play, CGRect(x: 39, y: 88, width: 23, height: 18)),
        (.pause, CGRect(x: 62, y: 88, width: 23, height: 18)),
        (.stop, CGRect(x: 85, y: 88, width: 23, height: 18)),
        (.next, CGRect(x: 108, y: 88, width: 23, height: 18)),
        (.eject, CGRect(x: 136, y: 89, width: 22, height: 16)),
        (.shuffle, CGRect(x: 164, y: 89, width: 47, height: 15)),
        (.repeats, CGRect(x: 210, y: 89, width: 28, height: 15)),
        (.equalizer, CGRect(x: 219, y: 58, width: 23, height: 12)),
        (.playlist, CGRect(x: 242, y: 58, width: 23, height: 12)),
        (.volume, MainLayout.volume),
        (.balance, MainLayout.balance),
        (.position, MainLayout.positionBar),
        (.timeDisplay, CGRect(x: 36, y: 26, width: 63, height: 13)),
        (.visualizer, MainLayout.visualizer),
        (.about, MainLayout.aboutRegion),
        (.clutterOptions, CGRect(x: 10, y: 22, width: 8, height: 8)),
        (.clutterAlwaysOnTop, CGRect(x: 10, y: 30, width: 8, height: 8)),
        (.clutterInfo, CGRect(x: 10, y: 38, width: 8, height: 8)),
        (.clutterDoubleSize, CGRect(x: 10, y: 46, width: 8, height: 8)),
        (.clutterVisualization, CGRect(x: 10, y: 54, width: 8, height: 9)),
        (.minimize, CGRect(x: 244, y: 3, width: 9, height: 9)),
        (.shade, CGRect(x: 254, y: 3, width: 9, height: 9)),
        (.close, CGRect(x: 264, y: 3, width: 9, height: 9)),
    ]

    private static let sliders: Set<Control> = [.volume, .balance, .position]

    private func control(at point: CGPoint) -> Control? {
        Self.regions.first { $0.1.contains(point) }?.0
    }

    override func mouseDown(with event: NSEvent) {
        let point = skinPoint(for: event)

        // Only the title bar drags the window; everywhere else is a control.
        if point.y < ClassicGeometry.titleBarHeight {
            (window as? SkinWindow)?.beginManagedDrag(with: event)
            return
        }

        guard let control = control(at: point) else {
            super.mouseDown(with: event)
            return
        }

        pressedControl = control
        needsDisplay = true

        if Self.sliders.contains(control) {
            emitSliderValue(control, at: point)
        }
    }

    // MARK: - Keyboard

    /// Winamp's own bindings. The letter keys are the ones people's hands still
    /// remember: z x c v b along the bottom row, left to right, exactly like a
    /// tape deck's transport.
    enum KeyCommand {
        case previous, play, pause, stop, next
        case openFile, jumpToFile
        case toggleRepeat, toggleShuffle
        case volumeUp, volumeDown, seekBack, seekForward
        case toggleAlwaysOnTop, toggleDoubleSize, togglePlaylist, toggleEqualizer
    }

    var onKeyCommand: ((KeyCommand) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        let characters = event.charactersIgnoringModifiers?.lowercased() ?? ""
        let command = event.modifierFlags.contains(.command)
        let option = event.modifierFlags.contains(.option)

        if command {
            switch characters {
            case "a": onKeyCommand?(.toggleAlwaysOnTop); return
            case "d": onKeyCommand?(.toggleDoubleSize); return
            default: break
            }
        }
        if option {
            switch characters {
            case "e": onKeyCommand?(.togglePlaylist); return
            case "g": onKeyCommand?(.toggleEqualizer); return
            default: break
            }
        }
        guard !command, !option else {
            super.keyDown(with: event)
            return
        }

        switch event.keyCode {
        case 126: onKeyCommand?(.volumeUp); return
        case 125: onKeyCommand?(.volumeDown); return
        case 123: onKeyCommand?(.seekBack); return
        case 124: onKeyCommand?(.seekForward); return
        default: break
        }

        switch characters {
        case "z": onKeyCommand?(.previous)
        case "x": onKeyCommand?(.play)
        case "c": onKeyCommand?(.pause)
        case "v": onKeyCommand?(.stop)
        case "b": onKeyCommand?(.next)
        case "l": onKeyCommand?(.openFile)
        case "j": onKeyCommand?(.jumpToFile)
        case "r": onKeyCommand?(.toggleRepeat)
        case "s": onKeyCommand?(.toggleShuffle)
        default: super.keyDown(with: event)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onContextMenu?(skinPoint(for: event))
    }

    /// The title bar's context menu.
    var onContextMenu: ((CGPoint) -> Void)?

    override func mouseDragged(with event: NSEvent) {
        guard let control = pressedControl else { return }
        if Self.sliders.contains(control) {
            emitSliderValue(control, at: skinPoint(for: event))
        } else {
            // A button only stays lit while the cursor is still over it.
            let inside = Self.regions.first { $0.0 == control }?.1.contains(skinPoint(for: event)) ?? false
            if !inside {
                pressedControl = nil
                needsDisplay = true
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            pressedControl = nil
            needsDisplay = true
        }
        guard let control = pressedControl, !Self.sliders.contains(control) else { return }
        guard Self.regions.first(where: { $0.0 == control })?.1.contains(skinPoint(for: event)) == true
        else { return }
        onControlActivated?(control)
    }

    private func emitSliderValue(_ control: Control, at point: CGPoint) {
        guard let rect = Self.regions.first(where: { $0.0 == control })?.1 else { return }

        switch control {
        case .volume:
            // The thumb is 14 wide, so the travel is shorter than the track.
            let travel = max(1, rect.width - 14)
            let value = (point.x - rect.minX - 7) / travel
            onSliderChanged?(control, max(0, min(1, value)))

        case .balance:
            let travel = max(1, rect.width - 14)
            var value = (point.x - rect.minX - 7) / travel * 2 - 1
            // Winamp snaps to dead centre, which is otherwise impossible to hit.
            if abs(value) < 0.08 { value = 0 }
            onSliderChanged?(control, max(-1, min(1, value)))

        case .position:
            let travel = max(1, rect.width - CGFloat(MainLayout.positionThumbWidth))
            let value = (point.x - rect.minX - CGFloat(MainLayout.positionThumbWidth) / 2) / travel
            onSliderChanged?(control, max(0, min(1, value)))

        default:
            break
        }
        needsDisplay = true
    }

    // MARK: - Bitmap text

    /// The scrolling title.
    ///
    /// Winamp only scrolls when the text does not fit; a short title sits
    /// still. When it does scroll, the text wraps around with a gap so it reads
    /// as a loop rather than a jump.
    private func drawMarquee(_ text: String, in rect: CGRect) {
        let width = text.count * BitmapFontTable.cellWidth
        let visible = Int(rect.width)

        guard width > visible else {
            marqueeWidth = 0
            drawText(text, at: Int(rect.minX), Int(rect.minY), maxWidth: visible)
            return
        }

        // The separator is part of the loop, so the wrap point is measured with
        // it included.
        let separator = "   ---   "
        let loop = text + separator
        marqueeWidth = loop.count * BitmapFontTable.cellWidth

        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.clip(
            to: CGRect(
                x: rect.minX * scale, y: rect.minY * scale,
                width: rect.width * scale, height: rect.height * scale
            )
        )
        // Two copies, so the tail of one runs into the head of the next.
        let origin = Int(rect.minX) - state.titleOffset
        drawText(loop, at: origin, Int(rect.minY))
        drawText(loop, at: origin + marqueeWidth, Int(rect.minY))
        context.restoreGState()
    }

    /// Width of one full loop of the marquee, or zero when it is not scrolling.
    private(set) var marqueeWidth = 0

    /// Advances the marquee by a pixel. Returns false when there is nothing to
    /// scroll, so the caller can skip redrawing.
    @discardableResult
    func stepMarquee() -> Bool {
        guard marqueeWidth > 0 else { return false }
        state.titleOffset = (state.titleOffset + 1) % marqueeWidth
        return true
    }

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
