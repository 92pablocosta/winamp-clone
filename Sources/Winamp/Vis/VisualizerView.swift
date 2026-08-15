import AppKit
import WinampSkin

/// The 76x16 panel in the main window.
///
/// A view of its own, rather than something the main window paints. It asks to
/// be redrawn twenty times a second, and as part of the front panel that meant
/// repainting every sprite in the window each time. As a subview, AppKit
/// repaints only these 1216 pixels.
final class VisualizerView: SpriteView {
    enum Mode: CaseIterable {
        case analyzer, oscilloscope, off

        var next: Mode {
            let all = Mode.allCases
            return all[((all.firstIndex(of: self) ?? 0) + 1) % all.count]
        }
    }

    var mode: Mode = .analyzer {
        didSet { needsDisplay = true }
    }
    var analyzer: SpectrumAnalyzer?
    var onClick: (() -> Void)?

    private var bars = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)
    private var waveform = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)
    /// Peak markers, in bar units, falling at their own rate.
    private var peaks = [Float](repeating: 0, count: SpectrumAnalyzer.barCount)

    private var panelSize: CGSize { MainLayout.visualizer.size }

    /// Pulls a fresh frame and asks for a redraw.
    func step() {
        guard mode != .off, let analyzer else { return }
        analyzer.snapshot(into: &bars, waveform: &waveform)
        for index in peaks.indices {
            peaks[index] = max(bars[index], peaks[index] - 0.015)
        }
        needsDisplay = true
    }

    /// One reusable RGBA buffer for the 76x16 panel.
    ///
    /// The frame is composed here and blitted as a single image. Painting it
    /// with per-pixel `CGContext.fill` calls instead meant up to 1216 fills a
    /// frame, twenty frames a second — around twenty-four thousand draw calls
    /// per second for a panel the size of a postage stamp.
    private var pixels = [UInt8](
        repeating: 0,
        count: Int(MainLayout.visualizer.width) * Int(MainLayout.visualizer.height) * 4
    )

    private func setPixel(_ x: Int, _ y: Int, _ color: SkinColor, width: Int) {
        let offset = (y * width + x) * 4
        guard offset >= 0, offset + 3 < pixels.count else { return }
        pixels[offset] = color.red
        pixels[offset + 1] = color.green
        pixels[offset + 2] = color.blue
        pixels[offset + 3] = 255
    }

    /// Fills the panel with a plausible spectrum, for offscreen renders that
    /// have no audio behind them. Documentation screenshots go through the real
    /// drawing code; only the numbers are stand-ins.
    func loadSampleFrame() {
        for index in bars.indices {
            let t = Double(index) / Double(bars.count)
            let envelope = pow(1 - t, 1.7)
            let ripple = 0.55 + 0.45 * sin(Double(index) * 0.9)
            bars[index] = Float(max(0.04, min(1, envelope * ripple * 1.25)))
            peaks[index] = min(1, bars[index] + 0.12)
        }
        for index in waveform.indices {
            let t = Double(index) / Double(waveform.count)
            waveform[index] = Float(sin(t * .pi * 6) * (1 - t * 0.5) * 0.7)
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let colors = skin.visColors
        let height = Int(panelSize.height)
        let width = Int(panelSize.width)

        // Background first, over the whole buffer.
        let background = colors.background
        for index in stride(from: 0, to: pixels.count, by: 4) {
            pixels[index] = background.red
            pixels[index + 1] = background.green
            pixels[index + 2] = background.blue
            pixels[index + 3] = 255
        }

        switch mode {
        case .analyzer:
            let gradient = Array(colors.analyzerGradient)
            let peakColor = colors.analyzerPeak
            for bar in 0..<min(SpectrumAnalyzer.barCount, width) {
                let magnitude = max(0, min(1, bars[bar]))
                let lit = Int((magnitude * Float(height)).rounded())
                for row in 0..<lit {
                    let shade = min(gradient.count - 1, row * gradient.count / height)
                    setPixel(bar, height - 1 - row, gradient[shade], width: width)
                }
                let peak = Int((max(0, min(1, peaks[bar])) * Float(height)).rounded())
                if peak > 0 {
                    setPixel(bar, height - peak, peakColor, width: width)
                }
            }

        case .oscilloscope:
            let shades = Array(colors.oscilloscope)
            let middle = Float(height) / 2
            for column in 0..<min(SpectrumAnalyzer.barCount, width) {
                let sample = max(-1, min(1, waveform[column]))
                let row = Int((middle - sample * middle).rounded())
                let clamped = max(0, min(height - 1, row))
                // Brighter towards the centre line, the way the original traced.
                let distance = abs(Double(clamped) - Double(middle)) / Double(middle)
                let shade = shades[min(shades.count - 1, Int(distance * Double(shades.count)))]
                setPixel(column, clamped, shade, width: width)
            }

        case .off:
            break
        }

        guard
            let provider = CGDataProvider(data: Data(pixels) as CFData),
            let image = CGImage(
                width: width, height: height,
                bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
            )
        else { return }
        draw(image, at: 0, 0)
    }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }
}
