import AppKit
import WinampSkin

/// The main player window.
@MainActor
final class MainWindow: SkinWindow {
    let playerView = MainWindowView()

    var state: PlayerDisplayState {
        get { playerView.state }
        set { playerView.state = newValue }
    }

    override var persistenceKey: String { "main" }
    override var regionWindow: SkinRegion.Window? { isShaded ? .windowShade : .normal }

    private let player: Player

    init(player: Player) {
        self.player = player
        super.init(unscaledContentSize: ClassicGeometry.mainSize)

        // Dragging is restricted to the title bar, the way Winamp does it —
        // the rest of the front panel is controls.
        isMovableByWindowBackground = false

        playerView.frame = NSRect(origin: .zero, size: ClassicGeometry.mainSize)
        playerView.autoresizingMask = [.width, .height]
        contentView = playerView

        // The title bar has a focused and an unfocused sprite, so the window
        // has to redraw when focus moves.
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(
                forName: name, object: self, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.playerView.needsDisplay = true
                }
            }
        }

        center.addObserver(
            forName: SkinStore.didChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshRegion()
                self?.playerView.needsDisplay = true
            }
        }

        WindowManager.shared.register(self)
        connectPlayer()
        applyRegion()
    }

    // MARK: - Wiring

    private func connectPlayer() {
        player.observe { [weak self] state in
            guard let self else { return }
            let trackChanged = self.playerView.state.title != state.title
            self.playerView.state = state
            if trackChanged { self.refreshPlaylist() }
        }

        playerView.onFilesDropped = { [weak self] urls in
            guard let self else { return }
            // A dropped skin changes the skin; anything else is music.
            let skins = urls.filter { SkinLibrary.isSkin($0) }
            if let skin = skins.last {
                SkinLibrary.apply(skin)
            }
            let audio = urls.filter { !SkinLibrary.isSkin($0) }
            if !audio.isEmpty { self.player.open(urls: audio) }
        }

        playerView.onSliderChanged = { [weak self] control, value in
            guard let self else { return }
            switch control {
            case .volume: self.player.setVolume(value)
            case .balance: self.player.setBalance(value)
            case .position: self.player.seek(toFraction: value)
            default: break
            }
        }

        playerView.onControlActivated = { [weak self] control in
            guard let self else { return }
            switch control {
            case .previous: self.player.previous()
            case .play: self.player.play()
            case .pause: self.player.pause()
            case .stop: self.player.stop()
            case .next: self.player.next()
            case .eject: self.openFiles()
            case .shuffle: self.player.toggleShuffle()
            case .repeats: self.player.toggleRepeat()
            case .timeDisplay: self.player.toggleTimeMode()
            case .visualizer, .clutterVisualization: self.cycleVisualizer()
            case .clutterAlwaysOnTop: self.toggleAlwaysOnTop()
            case .clutterDoubleSize: self.toggleDoubleSize()
            case .equalizer: self.toggleEqualizer()
            case .playlist: self.togglePlaylist()
            case .minimize: self.miniaturize(nil)
            case .shade: self.toggleShaded()
            case .close: NSApp.terminate(nil)
            case .clutterOptions: self.showOptionsMenu()
            case .clutterInfo: self.toggleLibrary()
            case .about: self.showAbout()
            default: break
            }
        }

        playerView.onKeyCommand = { [weak self] command in
            guard let self else { return }
            switch command {
            case .previous: self.player.previous()
            case .play: self.player.play()
            case .pause: self.player.pause()
            case .stop: self.player.stop()
            case .next: self.player.next()
            case .openFile: self.openFiles()
            case .jumpToFile: self.togglePlaylist()
            case .toggleRepeat: self.player.toggleRepeat()
            case .toggleShuffle: self.player.toggleShuffle()
            case .volumeUp: self.player.setVolume(self.player.state.volume + 0.05)
            case .volumeDown: self.player.setVolume(self.player.state.volume - 0.05)
            case .seekBack: self.nudge(seconds: -5)
            case .seekForward: self.nudge(seconds: 5)
            case .toggleAlwaysOnTop: self.toggleAlwaysOnTop()
            case .toggleDoubleSize: self.toggleDoubleSize()
            case .togglePlaylist: self.togglePlaylist()
            case .toggleEqualizer: self.toggleEqualizer()
            }
        }

        playerView.onContextMenu = { [weak self] point in
            self?.showOptionsMenu(at: point)
        }

        playerView.visualizerView.analyzer = player.analyzer
        playerView.visualizerView.onClick = { [weak self] in self?.cycleVisualizer() }
        startMarquee()
        startVisualizer()
    }

    /// The about box.
    ///
    /// States plainly what this is. A faithful copy of a well-known interface
    /// should not leave anyone guessing about who made it or where the artwork
    /// came from.
    private func showAbout() {
        let text =
            "An independent reconstruction of the classic Winamp interface, written from "
            + "scratch in Swift with AppKit and AVFoundation.\n\n"
            + "Not affiliated with or endorsed by Nullsoft or Radionomy. The default skin is "
            + "original artwork, generated in code. Classic .wsz skins remain the property of "
            + "the people who made them."

        let credits = NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor,
            ]
        )
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(
            options: [
                NSApplication.AboutPanelOptionKey.applicationName: "Winamp for macOS",
                NSApplication.AboutPanelOptionKey.credits: credits,
            ]
        )
    }

    private func nudge(seconds: TimeInterval) {
        let duration = player.engine.duration
        guard duration > 0 else { return }
        player.seek(toFraction: (player.engine.currentTime + seconds) / duration)
    }

    // MARK: - Library window

    let library = MediaLibrary()
    private var libraryWindow: LibraryWindow?

    private func toggleLibrary() {
        if let window = libraryWindow, window.isVisible {
            window.close()
            return
        }
        let window = libraryWindow ?? LibraryWindow(player: player, library: library)
        libraryWindow = window
        window.skinScale = skinScale
        if !WindowManager.shared.restorePosition(of: window) {
            window.setFrameOrigin(NSPoint(x: frame.maxX + 4, y: frame.minY))
        }
        window.refresh()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(window.libraryView)
    }

    // MARK: - Options menu

    /// The options menu, reachable from the clutter bar and by right-clicking
    /// the title bar.
    func showOptionsMenu(at point: CGPoint? = nil) {
        let menu = NSMenu()

        let skins = NSMenu()
        let base = NSMenuItem(title: "Default Skin", action: #selector(chooseBaseSkin), keyEquivalent: "")
        base.target = self
        skins.addItem(base)
        let installed = SkinLibrary.available()
        if !installed.isEmpty { skins.addItem(.separator()) }
        for skin in installed {
            let item = NSMenuItem(title: skin.name, action: #selector(chooseSkin(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = skin.url as NSURL
            skins.addItem(item)
        }
        skins.addItem(.separator())
        let reveal = NSMenuItem(
            title: "Open Skins Folder", action: #selector(revealSkinsFolder), keyEquivalent: ""
        )
        reveal.target = self
        skins.addItem(reveal)

        let skinsItem = NSMenuItem(title: "Skins", action: nil, keyEquivalent: "")
        skinsItem.submenu = skins
        menu.addItem(skinsItem)
        menu.addItem(.separator())

        let onTop = NSMenuItem(title: "Always on Top", action: #selector(menuAlwaysOnTop), keyEquivalent: "")
        onTop.target = self
        onTop.state = level == .floating ? .on : .off
        menu.addItem(onTop)

        let doubleSize = NSMenuItem(title: "Double Size", action: #selector(menuDoubleSize), keyEquivalent: "")
        doubleSize.target = self
        doubleSize.state = skinScale == 2 ? .on : .off
        menu.addItem(doubleSize)

        let libraryItem = NSMenuItem(title: "Media Library", action: #selector(menuLibrary), keyEquivalent: "")
        libraryItem.target = self
        menu.addItem(libraryItem)
        menu.addItem(.separator())

        let shade = NSMenuItem(title: "Windowshade", action: #selector(menuShade), keyEquivalent: "")
        shade.target = self
        shade.state = isShaded ? .on : .off
        menu.addItem(shade)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Winamp", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        menu.addItem(quit)

        let origin = point ?? CGPoint(x: MainLayout.clutterBar.x + 10, y: MainLayout.clutterBar.y)
        menu.popUp(
            positioning: nil,
            at: NSPoint(x: origin.x * skinScale, y: origin.y * skinScale),
            in: playerView
        )
    }

    @objc private func chooseSkin(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? NSURL else { return }
        SkinLibrary.apply(url as URL)
    }

    @objc private func chooseBaseSkin() { SkinLibrary.useBaseSkin() }

    @objc private func revealSkinsFolder() {
        SkinLibrary.ensureDirectory()
        NSWorkspace.shared.open(SkinLibrary.directory)
    }

    @objc private func menuAlwaysOnTop() { toggleAlwaysOnTop() }
    @objc private func menuDoubleSize() { toggleDoubleSize() }
    @objc private func menuShade() { toggleShaded() }
    @objc private func menuLibrary() { toggleLibrary() }

    // MARK: - Playlist window

    private var playlistWindow: PlaylistWindow?

    private func togglePlaylist() {
        if let window = playlistWindow, window.isVisible {
            window.close()
            playerView.state.playlistVisible = false
            return
        }

        let window = playlistWindow ?? PlaylistWindow(player: player)
        playlistWindow = window
        window.onClosed = { [weak self] in self?.playerView.state.playlistVisible = false }
        window.skinScale = skinScale
        // Below the main window, or below the equalizer when that is open.
        let anchor = (equalizerWindow?.isVisible == true) ? equalizerWindow!.frame : frame
        window.setFrameOrigin(NSPoint(x: frame.minX, y: anchor.minY - window.frame.height))
        window.refresh()
        window.makeKeyAndOrderFront(nil)
        playerView.state.playlistVisible = true
    }

    /// Keeps the playlist in step when the player changes track by itself.
    private func refreshPlaylist() {
        playlistWindow?.refresh()
    }

    // MARK: - Equalizer window

    private var equalizerWindow: EqualizerWindow?

    private func toggleEqualizer() {
        if let window = equalizerWindow, window.isVisible {
            window.close()
            setEqualizerVisible(false)
            return
        }

        let window = equalizerWindow ?? EqualizerWindow(player: player)
        equalizerWindow = window
        window.onClosed = { [weak self] in self?.setEqualizerVisible(false) }
        window.skinScale = skinScale
        // Docked directly beneath the main window, where Winamp puts it.
        window.setFrameOrigin(
            NSPoint(x: frame.minX, y: frame.minY - window.frame.height)
        )
        window.makeKeyAndOrderFront(nil)
        setEqualizerVisible(true)
    }

    private func setEqualizerVisible(_ visible: Bool) {
        playerView.state.equalizerVisible = visible
    }

    private func cycleVisualizer() {
        playerView.visualizerView.mode = playerView.visualizerView.mode.next
    }

    /// The visualizer redraws at about 20 frames a second, which is close to
    /// what the original managed and far cheaper than matching the display.
    private func startVisualizer() {
        let timer = Timer(timeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.playerView.visualizerView.step()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        visualizerTimer = timer
    }

    private var visualizerTimer: Timer?

    // MARK: - Window options

    private func toggleAlwaysOnTop() {
        level = (level == .floating) ? .normal : .floating
    }

    private func toggleDoubleSize() {
        // Double size is a property of the whole player, not of one window.
        WindowManager.shared.setScale(skinScale == 1 ? 2 : 1)
    }

    /// The marquee advances a pixel at a time. Winamp's cadence is slow enough
    /// to read and fast enough not to feel stuck.
    private func startMarquee() {
        let timer = Timer(timeInterval: 0.15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                _ = self?.playerView.stepMarquee()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        marqueeTimer = timer
    }

    private var marqueeTimer: Timer?

    private func openFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio]
        panel.prompt = "Play"
        panel.begin { [weak self] response in
            guard response == .OK, let self, !panel.urls.isEmpty else { return }
            self.player.open(urls: panel.urls, replacingPlaylist: true)
        }
    }

    override var skinScale: CGFloat {
        didSet { playerView.scale = skinScale }
    }

    /// Applies the skin's `region.txt` shape, when it has one. Most skins do
    /// not, in which case the window stays a plain rectangle.
    private func applyRegion() {
        refreshRegion()
    }
}
