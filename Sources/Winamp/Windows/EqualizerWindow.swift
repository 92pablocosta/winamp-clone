import AppKit
import WinampSkin

/// The equalizer window.
@MainActor
final class EqualizerWindow: SkinWindow {
    let equalizerView = EqualizerView()

    override var persistenceKey: String { "equalizer" }
    override var regionWindow: SkinRegion.Window? {
        isShaded ? .equalizerWindowShade : .equalizer
    }

    private let player: Player

    /// Raised when the window closes itself, so the main window's EQ toggle can
    /// go back to its unlit state.
    var onClosed: (() -> Void)?

    init(player: Player) {
        self.player = player
        super.init(unscaledContentSize: ClassicGeometry.equalizerSize)

        isMovableByWindowBackground = false
        equalizerView.frame = NSRect(origin: .zero, size: ClassicGeometry.equalizerSize)
        equalizerView.autoresizingMask = [.width, .height]
        contentView = equalizerView

        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(forName: name, object: self, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.equalizerView.needsDisplay = true }
            }
        }

        WindowManager.shared.register(self)
        refreshRegion()
        connect()
    }

    override var skinScale: CGFloat {
        didSet { equalizerView.scale = skinScale }
    }

    private func connect() {
        // Seed the view from the engine so the two never start out disagreeing.
        equalizerView.isEnabled = player.engine.equalizerEnabled
        equalizerView.preamp = Double(player.engine.preamp) / 12
        for index in 0..<EqualizerLayout.bandCount {
            equalizerView.gains[index] = Double(player.engine.gain(forBand: index)) / 12
        }

        equalizerView.onGainChanged = { [weak self] control, value in
            guard let self else { return }
            switch control {
            case .preamp:
                self.equalizerView.preamp = value
                self.player.engine.preamp = Float(value * 12)
            case .band(let index):
                self.equalizerView.gains[index] = value
                self.player.engine.setGain(Float(value * 12), forBand: index)
                self.autoEnableIfNeeded()
            default:
                break
            }
        }

        equalizerView.onControlActivated = { [weak self] control in
            guard let self else { return }
            switch control {
            case .on:
                self.equalizerView.isEnabled.toggle()
                self.player.engine.equalizerEnabled = self.equalizerView.isEnabled
                self.equalizerView.needsDisplay = true
            case .auto:
                self.equalizerView.isAuto.toggle()
                self.equalizerView.needsDisplay = true
            case .presets:
                self.showPresets()
            case .close:
                self.close()
                self.onClosed?()
            case .shade:
                self.toggleShaded()
            default:
                break
            }
        }
    }

    /// Moving a band with the equalizer switched off does nothing audible,
    /// which reads as broken. Winamp turns it on for you.
    private func autoEnableIfNeeded() {
        guard !equalizerView.isEnabled else { return }
        equalizerView.isEnabled = true
        player.engine.equalizerEnabled = true
        equalizerView.needsDisplay = true
    }

    // MARK: - Presets

    private func showPresets() {
        let menu = NSMenu()
        for preset in EqualizerPreset.builtIn {
            let item = NSMenuItem(
                title: preset.name, action: #selector(applyPreset(_:)), keyEquivalent: ""
            )
            item.target = self
            item.representedObject = preset
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let flat = NSMenuItem(title: "Reset", action: #selector(applyPreset(_:)), keyEquivalent: "")
        flat.target = self
        flat.representedObject = EqualizerPreset.flat
        menu.addItem(flat)

        let origin = NSPoint(
            x: EqualizerLayout.presetsButton.minX * skinScale,
            y: (EqualizerLayout.presetsButton.maxY) * skinScale
        )
        menu.popUp(positioning: nil, at: origin, in: equalizerView)
    }

    @objc private func applyPreset(_ sender: NSMenuItem) {
        guard let preset = sender.representedObject as? EqualizerPreset else { return }
        equalizerView.preamp = preset.preamp
        player.engine.preamp = Float(preset.preamp * 12)
        for (index, value) in preset.gains.enumerated() where index < EqualizerLayout.bandCount {
            equalizerView.gains[index] = value
            player.engine.setGain(Float(value * 12), forBand: index)
        }
        if !equalizerView.isEnabled {
            equalizerView.isEnabled = true
            player.engine.equalizerEnabled = true
        }
        equalizerView.needsDisplay = true
    }
}

/// A named set of band gains, each -1...1 for -12...+12 dB.
///
/// Unchecked sendability is safe here and nowhere near a shortcut: every stored
/// property is a `let` holding a value type, so there is no mutable state to
/// share. It is a class only because `NSMenuItem.representedObject` is the
/// tidiest way to carry a preset through a menu selection.
final class EqualizerPreset: NSObject, @unchecked Sendable {
    let name: String
    let preamp: Double
    let gains: [Double]

    init(_ name: String, preamp: Double = 0, _ gains: [Double]) {
        self.name = name
        self.preamp = preamp
        self.gains = gains
    }

    static let flat = EqualizerPreset("Flat", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])

    /// Shapes for the ten bands at 60, 170, 310, 600, 1k, 3k, 6k, 12k, 14k
    /// and 16k Hz.
    static let builtIn: [EqualizerPreset] = [
        EqualizerPreset("Rock", [0.5, 0.35, -0.2, -0.35, -0.1, 0.2, 0.45, 0.55, 0.55, 0.55]),
        EqualizerPreset("Pop", [-0.1, 0.2, 0.4, 0.45, 0.3, -0.05, -0.15, -0.15, -0.1, -0.1]),
        EqualizerPreset("Jazz", [0.35, 0.25, 0.1, 0.2, -0.15, -0.15, 0, 0.15, 0.3, 0.4]),
        EqualizerPreset("Classical", [0.3, 0.25, 0.2, 0.15, -0.1, -0.1, 0, 0.2, 0.3, 0.35]),
        EqualizerPreset("Dance", [0.55, 0.4, 0.15, -0.1, -0.1, -0.3, -0.3, 0, 0.2, 0.3]),
        EqualizerPreset("Bass", preamp: -0.1, [0.7, 0.6, 0.5, 0.3, 0.05, -0.15, -0.3, -0.35, -0.35, -0.35]),
        EqualizerPreset("Treble", preamp: -0.1, [-0.4, -0.4, -0.35, -0.2, 0.05, 0.3, 0.55, 0.7, 0.7, 0.7]),
        EqualizerPreset("Vocal", [-0.25, -0.35, -0.15, 0.25, 0.45, 0.45, 0.3, 0.1, -0.05, -0.2]),
    ]
}
