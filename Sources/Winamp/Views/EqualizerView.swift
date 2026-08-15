import AppKit
import WinampSkin

/// Where every control sits in the 275x116 equalizer window.
enum EqualizerLayout {
    static let closeButton = CGPoint(x: 264, y: 3)
    static let shadeButton = CGPoint(x: 254, y: 3)

    static let onButton = CGRect(x: 14, y: 18, width: 26, height: 12)
    static let autoButton = CGRect(x: 39, y: 18, width: 32, height: 12)
    static let presetsButton = CGRect(x: 217, y: 18, width: 44, height: 12)

    static let graph = CGRect(x: 86, y: 17, width: 113, height: 19)

    static let preamp = CGRect(x: 21, y: 38, width: 14, height: 63)
    static let firstBand = CGRect(x: 78, y: 38, width: 14, height: 63)
    static let bandSpacing = 18
    static let bandCount = 10

    /// Travel of an 11px thumb inside a 63px slider.
    static let sliderTravel = 63 - 11

    /// The slider film strip inside eqmain.bmp: 28 frames of 14x63, laid out
    /// as fourteen columns by two rows inside the 209x129 block at (13,164).
    static let stripOrigin = (x: 13, y: 164)
    static let stripColumns = 14
    static let stripPitch = (x: 15, y: 66)
    static let stripFrames = 28

    static func bandRect(_ index: Int) -> CGRect {
        CGRect(
            x: firstBand.minX + CGFloat(index * bandSpacing),
            y: firstBand.minY,
            width: firstBand.width,
            height: firstBand.height
        )
    }
}

/// The equalizer window's view.
final class EqualizerView: SpriteView {
    enum Control: Equatable {
        case close, shade, on, auto, presets, preamp, band(Int), graph
    }

    /// Band gains and preamp, each -1...1 mapping to -12...+12 dB.
    var gains = [Double](repeating: 0, count: EqualizerLayout.bandCount)
    var preamp: Double = 0
    var isEnabled = false
    var isAuto = false

    var onControlActivated: ((Control) -> Void)?
    var onGainChanged: ((Control, Double) -> Void)?

    private var pressed: Control?

    private var isShaded: Bool { (window as? SkinWindow)?.isShaded ?? false }

    override func draw(_ dirtyRect: NSRect) {
        clipToRegion()
        if isShaded {
            let focused = window?.isKeyWindow ?? false
            draw(focused ? .eqShadeBackgroundSelected : .eqShadeBackground, at: 0, 0)
            draw(.eqMaximizeButtonActive, at: 254, 3)
            draw(.eqShadeCloseButton, at: 264, 3)
            return
        }
        draw(.eqWindowBackground, at: 0, 0)

        let focused = window?.isKeyWindow ?? false
        draw(focused ? .eqTitleBarSelected : .eqTitleBar, at: 0, 0)

        draw(
            pressed == .close ? .eqCloseButtonActive : .eqCloseButton,
            at: Int(EqualizerLayout.closeButton.x), Int(EqualizerLayout.closeButton.y)
        )

        drawToggles()
        drawSliders()
        drawGraph()
    }

    private func drawToggles() {
        let on: Sprite =
            pressed == .on
            ? (isEnabled ? .eqOnButtonSelectedDepressed : .eqOnButtonDepressed)
            : (isEnabled ? .eqOnButtonSelected : .eqOnButton)
        draw(on, at: Int(EqualizerLayout.onButton.minX), Int(EqualizerLayout.onButton.minY))

        let auto: Sprite =
            pressed == .auto
            ? (isAuto ? .eqAutoButtonSelectedDepressed : .eqAutoButtonDepressed)
            : (isAuto ? .eqAutoButtonSelected : .eqAutoButton)
        draw(auto, at: Int(EqualizerLayout.autoButton.minX), Int(EqualizerLayout.autoButton.minY))

        draw(
            pressed == .presets ? .eqPresetsButtonSelected : .eqPresetsButton,
            at: Int(EqualizerLayout.presetsButton.minX), Int(EqualizerLayout.presetsButton.minY)
        )
    }

    private func drawSliders() {
        drawSlider(value: preamp, in: EqualizerLayout.preamp, control: .preamp)
        for index in 0..<EqualizerLayout.bandCount {
            drawSlider(value: gains[index], in: EqualizerLayout.bandRect(index), control: .band(index))
        }
    }

    private func drawSlider(value: Double, in rect: CGRect, control: Control) {
        // The background frame reflects how far the slider is from centre, so
        // the band colours run green through red as it is pushed.
        let normalised = max(0, min(1, (value + 1) / 2))
        let frame = min(
            EqualizerLayout.stripFrames - 1,
            Int((normalised * Double(EqualizerLayout.stripFrames - 1)).rounded())
        )
        let column = frame % EqualizerLayout.stripColumns
        let row = frame / EqualizerLayout.stripColumns
        draw(
            .eqmain,
            sourceX: EqualizerLayout.stripOrigin.x + column * EqualizerLayout.stripPitch.x,
            sourceY: EqualizerLayout.stripOrigin.y + row * EqualizerLayout.stripPitch.y,
            width: Int(rect.width), height: Int(rect.height),
            at: Int(rect.minX), Int(rect.minY)
        )

        // The thumb: +1 is the top of the slider, -1 the bottom.
        let travel = Double(EqualizerLayout.sliderTravel)
        let offset = Int(((1 - normalised) * travel).rounded())
        draw(
            pressed == control ? .eqSliderThumbSelected : .eqSliderThumb,
            at: Int(rect.minX) + 1, Int(rect.minY) + offset
        )
    }

    /// The response curve. The colour for each row comes from the one-pixel
    /// column the skin provides for exactly this purpose.
    private func drawGraph() {
        draw(.eqGraphBackground, at: Int(EqualizerLayout.graph.minX), Int(EqualizerLayout.graph.minY))

        guard let colors = skin.region(.eqmain, 115, 294, 1, 19) else { return }
        let height = Int(EqualizerLayout.graph.height)
        let width = Int(EqualizerLayout.graph.width)

        for x in 0..<width {
            // Interpolate between bands across the width of the graph.
            let position = Double(x) / Double(width - 1) * Double(EqualizerLayout.bandCount - 1)
            let low = Int(position)
            let high = min(EqualizerLayout.bandCount - 1, low + 1)
            let blend = position - Double(low)
            let value = gains[low] * (1 - blend) + gains[high] * blend

            let row = Int(((1 - (value + 1) / 2) * Double(height - 1)).rounded())
            let clamped = max(0, min(height - 1, row))
            guard let pixel = colors.cropping(to: CGRect(x: 0, y: clamped, width: 1, height: 1))
            else { continue }
            draw(pixel, at: Int(EqualizerLayout.graph.minX) + x, Int(EqualizerLayout.graph.minY) + clamped)
        }
    }

    // MARK: - Mouse

    private func control(at point: CGPoint) -> Control? {
        if EqualizerLayout.preamp.contains(point) { return .preamp }
        for index in 0..<EqualizerLayout.bandCount where EqualizerLayout.bandRect(index).contains(point) {
            return .band(index)
        }
        if EqualizerLayout.onButton.contains(point) { return .on }
        if EqualizerLayout.autoButton.contains(point) { return .auto }
        if EqualizerLayout.presetsButton.contains(point) { return .presets }
        let close = CGRect(origin: EqualizerLayout.closeButton, size: CGSize(width: 9, height: 9))
        if close.contains(point) { return .close }
        let shade = CGRect(origin: EqualizerLayout.shadeButton, size: CGSize(width: 9, height: 9))
        if shade.contains(point) { return .shade }
        return nil
    }

    private func isSlider(_ control: Control) -> Bool {
        if case .band = control { return true }
        return control == .preamp
    }

    override func mouseDown(with event: NSEvent) {
        let point = skinPoint(for: event)
        if point.y < ClassicGeometry.titleBarHeight {
            (window as? SkinWindow)?.beginManagedDrag(with: event)
            return
        }
        guard let control = control(at: point) else { return }
        pressed = control
        needsDisplay = true
        if isSlider(control) { emitGain(control, at: point) }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let pressed, isSlider(pressed) else { return }
        emitGain(pressed, at: skinPoint(for: event))
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            pressed = nil
            needsDisplay = true
        }
        guard let pressed, !isSlider(pressed) else { return }
        guard control(at: skinPoint(for: event)) == pressed else { return }
        onControlActivated?(pressed)
    }

    private func emitGain(_ control: Control, at point: CGPoint) {
        let rect: CGRect
        switch control {
        case .preamp: rect = EqualizerLayout.preamp
        case .band(let index): rect = EqualizerLayout.bandRect(index)
        default: return
        }
        // The thumb centres on the cursor, so the usable travel excludes it.
        let travel = Double(EqualizerLayout.sliderTravel)
        let offset = Double(point.y - rect.minY) - 5.5
        let normalised = 1 - max(0, min(1, offset / travel))
        onGainChanged?(control, normalised * 2 - 1)
        needsDisplay = true
    }
}
