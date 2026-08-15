import AVFoundation
import Foundation

/// An index of the user's music.
///
/// Kept deliberately simple: a flat list of entries persisted as JSON. A
/// database would be the right answer at a hundred thousand tracks; at the size
/// a person actually keeps on a laptop, loading one file at launch is faster
/// and has no schema to migrate.
@MainActor
final class MediaLibrary {
    struct Entry: Codable, Identifiable, Equatable {
        var path: String
        var title: String
        var artist: String?
        var album: String?
        var duration: TimeInterval
        var sampleRate: Int
        var channelCount: Int
        var bitrate: Int?

        var id: String { path }
        var url: URL { URL(fileURLWithPath: path) }

        var displayName: String {
            if let artist, !artist.isEmpty { return "\(artist) - \(title)" }
            return title
        }

        /// Everything searchable about this entry, folded once at index time so
        /// searching does not lowercase the world on every keystroke.
        var searchKey: String {
            [title, artist ?? "", album ?? "", path].joined(separator: " ").lowercased()
        }
    }

    private(set) var entries: [Entry] = []
    private(set) var folders: [URL] = []
    private(set) var isScanning = false

    /// Raised as scanning progresses so the window can redraw.
    var onChange: (() -> Void)?

    private var searchKeys: [String] = []

    // MARK: - Storage

    private static var storageDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.homeDirectoryForCurrentUser
        return base.appendingPathComponent("Winamp", isDirectory: true)
    }

    private static var indexURL: URL {
        storageDirectory.appendingPathComponent("library.json")
    }

    private struct Stored: Codable {
        var folders: [String]
        var entries: [Entry]
    }

    func load() {
        guard
            let data = try? Data(contentsOf: Self.indexURL),
            let stored = try? JSONDecoder().decode(Stored.self, from: data)
        else { return }
        folders = stored.folders.map { URL(fileURLWithPath: $0) }
        entries = stored.entries
        rebuildSearchKeys()
        onChange?()
    }

    func save() {
        try? FileManager.default.createDirectory(
            at: Self.storageDirectory, withIntermediateDirectories: true
        )
        let stored = Stored(folders: folders.map(\.path), entries: entries)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        try? data.write(to: Self.indexURL, options: .atomic)
    }

    // MARK: - Scanning

    func addFolder(_ url: URL) async {
        if !folders.contains(url) { folders.append(url) }
        await rescan()
    }

    func removeFolder(_ url: URL) {
        folders.removeAll { $0 == url }
        entries.removeAll { $0.path.hasPrefix(url.path) }
        rebuildSearchKeys()
        save()
        onChange?()
    }

    /// Walks every watched folder and rebuilds the index.
    ///
    /// Files already indexed keep their existing entry, so a rescan of a large
    /// folder only pays for what is actually new.
    func rescan() async {
        guard !isScanning else { return }
        isScanning = true
        defer {
            isScanning = false
            save()
            onChange?()
        }

        let known = Dictionary(uniqueKeysWithValues: entries.map { ($0.path, $0) })
        var found: [Entry] = []

        for folder in folders {
            let urls = Self.audioFiles(in: folder)
            for url in urls {
                if let existing = known[url.path] {
                    found.append(existing)
                    continue
                }
                guard var track = MetadataReader.read(url) else { continue }
                track = await MetadataReader.enrich(track)
                found.append(
                    Entry(
                        path: url.path,
                        title: track.title,
                        artist: track.artist,
                        album: nil,
                        duration: track.duration,
                        sampleRate: track.sampleRate,
                        channelCount: track.channelCount,
                        bitrate: track.bitrate
                    )
                )
                // Publish as we go: a big folder should fill the window
                // progressively rather than freeze it and appear at the end.
                if found.count % 25 == 0 {
                    entries = found
                    rebuildSearchKeys()
                    onChange?()
                }
            }
        }

        entries = found.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
        rebuildSearchKeys()
    }

    private nonisolated static func audioFiles(in folder: URL) -> [URL] {
        guard
            let walker = FileManager.default.enumerator(
                at: folder, includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        else { return [] }
        return walker.compactMap { $0 as? URL }
            .filter { Player.supportedExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    // MARK: - Search

    private func rebuildSearchKeys() {
        searchKeys = entries.map(\.searchKey)
    }

    /// All terms must appear somewhere in the entry, in any order, which is
    /// what people expect when they type an artist and half a title.
    func search(_ query: String) -> [Entry] {
        let terms = query.lowercased().split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return entries }
        var matches: [Entry] = []
        for (index, key) in searchKeys.enumerated() where terms.allSatisfy({ key.contains($0) }) {
            matches.append(entries[index])
        }
        return matches
    }

    func tracks(for entries: [Entry]) -> [URL] {
        entries.map(\.url)
    }
}
