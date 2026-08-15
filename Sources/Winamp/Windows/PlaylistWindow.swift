import AppKit
import UniformTypeIdentifiers
import WinampSkin

/// The playlist editor.
@MainActor
final class PlaylistWindow: SkinWindow {
    let listView = PlaylistView()

    override var persistenceKey: String { "playlist" }

    private let player: Player
    var onClosed: (() -> Void)?

    init(player: Player) {
        self.player = player
        super.init(unscaledContentSize: ClassicGeometry.playlistMinSize)

        isMovableByWindowBackground = false
        listView.frame = NSRect(origin: .zero, size: ClassicGeometry.playlistMinSize)
        listView.autoresizingMask = [.width, .height]
        contentView = listView

        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(forName: name, object: self, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.listView.needsDisplay = true }
            }
        }

        WindowManager.shared.register(self)
        connect()
        refresh()
    }

    override var skinScale: CGFloat {
        didSet { listView.scale = skinScale }
    }

    /// Pulls the current playlist into the view.
    func refresh() {
        listView.tracks = player.playlist.tracks
        listView.currentIndex = player.playlist.currentIndex
        listView.scrollToCurrent()
    }

    private func connect() {
        listView.onClose = { [weak self] in
            self?.close()
            self?.onClosed?()
        }

        listView.onPlayTrack = { [weak self] index in
            guard let self else { return }
            guard self.player.playlist.select(index) != nil else { return }
            self.player.playCurrent()
            self.refresh()
        }

        listView.onResize = { [weak self] size in
            self?.applyContentSize(size)
            self?.listView.needsDisplay = true
        }

        listView.onMoveTracks = { [weak self] indices, destination in
            guard let self else { return }
            self.player.playlist.move(indices, to: destination)
            self.listView.selection.removeAll()
            self.refresh()
        }

        listView.onMenu = { [weak self] menu, origin in
            self?.showMenu(menu, at: origin)
        }
    }

    // MARK: - Menus

    private func showMenu(_ menu: PlaylistView.Menu, at origin: CGPoint) {
        let items: [(String, () -> Void)]

        switch menu {
        case .add:
            items = [
                ("Add File…", { [weak self] in self?.addFiles(directories: false) }),
                ("Add Folder…", { [weak self] in self?.addFiles(directories: true) }),
            ]
        case .remove:
            items = [
                ("Remove Selected", { [weak self] in self?.removeSelected() }),
                ("Crop to Selected", { [weak self] in self?.cropToSelection() }),
                ("Remove All", { [weak self] in self?.removeAll() }),
            ]
        case .select:
            items = [
                ("Select All", { [weak self] in self?.selectAll() }),
                ("Select None", { [weak self] in self?.listView.selection.removeAll() }),
                ("Invert Selection", { [weak self] in self?.invertSelection() }),
            ]
        case .misc:
            items = [
                ("Sort by Title", { [weak self] in self?.sort { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending } }),
                ("Sort by Path", { [weak self] in self?.sort { $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending } }),
                ("Reverse", { [weak self] in self?.reverse() }),
                ("Randomize", { [weak self] in self?.randomize() }),
            ]
        case .list:
            items = [
                ("New Playlist", { [weak self] in self?.removeAll() }),
                ("Open Playlist…", { [weak self] in self?.openPlaylist() }),
                ("Save Playlist…", { [weak self] in self?.savePlaylist() }),
            ]
        }

        let nsMenu = NSMenu()
        for (title, action) in items {
            let item = NSMenuItem(title: title, action: #selector(runAction(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = ActionBox(action)
            nsMenu.addItem(item)
        }
        nsMenu.popUp(
            positioning: nil,
            at: NSPoint(x: origin.x * skinScale, y: origin.y * skinScale),
            in: listView
        )
    }

    @objc private func runAction(_ sender: NSMenuItem) {
        (sender.representedObject as? ActionBox)?.run()
    }

    /// Carries a closure through `NSMenuItem.representedObject`, which only
    /// takes objects.
    private final class ActionBox: NSObject {
        private let action: () -> Void
        init(_ action: @escaping () -> Void) { self.action = action }
        func run() { action() }
    }

    // MARK: - Editing

    private func addFiles(directories: Bool) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = directories
        panel.canChooseFiles = !directories
        if !directories { panel.allowedContentTypes = [.audio] }
        panel.begin { [weak self] response in
            guard response == .OK, let self, !panel.urls.isEmpty else { return }
            self.player.open(urls: panel.urls, startPlaying: false)
            self.refresh()
        }
    }

    private func removeSelected() {
        let selection = listView.selection
        guard !selection.isEmpty else { return }
        player.playlist.remove(atOffsets: IndexSet(selection))
        listView.selection.removeAll()
        refresh()
    }

    private func cropToSelection() {
        let selection = listView.selection
        guard !selection.isEmpty else { return }
        let doomed = Set(player.playlist.tracks.indices).subtracting(selection)
        player.playlist.remove(atOffsets: IndexSet(doomed))
        listView.selection.removeAll()
        refresh()
    }

    private func removeAll() {
        player.stop()
        player.playlist.removeAll()
        listView.selection.removeAll()
        refresh()
    }

    private func selectAll() {
        listView.selection = Set(player.playlist.tracks.indices)
    }

    private func invertSelection() {
        let all = Set(player.playlist.tracks.indices)
        listView.selection = all.subtracting(listView.selection)
    }

    private func sort(_ areInOrder: (Track, Track) -> Bool) {
        reorder(player.playlist.tracks.sorted(by: areInOrder))
    }

    private func reverse() {
        reorder(player.playlist.tracks.reversed())
    }

    private func randomize() {
        reorder(player.playlist.tracks.shuffled())
    }

    /// Reordering must not interrupt playback, so the playing track is found
    /// again by identity afterwards.
    private func reorder(_ newOrder: [Track]) {
        let playing = player.playlist.current
        player.playlist.reorder(newOrder, keepingCurrent: playing)
        listView.selection.removeAll()
        refresh()
    }

    // MARK: - Playlist files

    private func openPlaylist() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "m3u"), UTType(filenameExtension: "pls")]
            .compactMap { $0 }
        panel.begin { [weak self] response in
            guard response == .OK, let self, let url = panel.url else { return }
            let urls = PlaylistFile.read(url)
            guard !urls.isEmpty else { return }
            self.player.open(urls: urls, replacingPlaylist: true, startPlaying: false)
            self.refresh()
        }
    }

    private func savePlaylist() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "m3u")].compactMap { $0 }
        panel.nameFieldStringValue = "playlist.m3u"
        panel.begin { [weak self] response in
            guard response == .OK, let self, let url = panel.url else { return }
            do {
                try PlaylistFile.write(self.player.playlist.tracks, to: url)
            } catch {
                NSSound.beep()
            }
        }
    }
}
