import AppKit
import WinampSkin

/// The media library window.
@MainActor
final class LibraryWindow: SkinWindow {
    let libraryView = LibraryView()

    override var persistenceKey: String { "library" }

    private let player: Player
    private let library: MediaLibrary
    private var results: [MediaLibrary.Entry] = []

    var onClosed: (() -> Void)?

    init(player: Player, library: MediaLibrary) {
        self.player = player
        self.library = library
        super.init(unscaledContentSize: CGSize(width: 350, height: 232))

        isMovableByWindowBackground = false
        libraryView.frame = NSRect(origin: .zero, size: CGSize(width: 350, height: 232))
        libraryView.autoresizingMask = [.width, .height]
        contentView = libraryView

        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.addObserver(forName: name, object: self, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.libraryView.needsDisplay = true }
            }
        }
        center.addObserver(forName: SkinStore.didChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.libraryView.needsDisplay = true }
        }

        WindowManager.shared.register(self)
        connect()
        refresh()
    }

    override var skinScale: CGFloat {
        didSet { libraryView.scale = skinScale }
    }

    private func connect() {
        library.onChange = { [weak self] in self?.refresh() }

        libraryView.onQueryChanged = { [weak self] _ in self?.refresh() }

        libraryView.onClose = { [weak self] in
            self?.close()
            self?.onClosed?()
        }

        libraryView.onResize = { [weak self] size in
            self?.applyContentSize(size)
            self?.libraryView.needsDisplay = true
        }

        libraryView.onAddFolder = { [weak self] in self?.chooseFolder() }

        libraryView.onEnqueue = { [weak self] indices in
            guard let self else { return }
            let urls = indices.compactMap { self.results.indices.contains($0) ? self.results[$0].url : nil }
            guard !urls.isEmpty else { return }
            self.player.open(urls: urls, startPlaying: false)
        }

        libraryView.onPlay = { [weak self] indices in
            guard let self, let first = indices.first, self.results.indices.contains(first) else {
                return
            }
            self.player.open(urls: [self.results[first].url], replacingPlaylist: true)
        }
    }

    /// Re-runs the current search and updates the readout.
    func refresh() {
        results = library.search(libraryView.query)
        libraryView.entries = results
        libraryView.statusText =
            library.isScanning
            ? "scanning… \(library.entries.count)"
            : "\(results.count) of \(library.entries.count)"
        libraryView.needsDisplay = true
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Add to Library"
        panel.begin { [weak self] response in
            guard response == .OK, let self else { return }
            for url in panel.urls {
                Task { await self.library.addFolder(url) }
            }
        }
    }
}
