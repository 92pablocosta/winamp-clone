import Foundation

/// Reading and writing `.m3u` and `.pls` playlists.
enum PlaylistFile {
    enum Format: String, CaseIterable {
        case m3u, pls

        static func of(_ url: URL) -> Format? {
            Format(rawValue: url.pathExtension.lowercased().replacingOccurrences(of: "m3u8", with: "m3u"))
        }
    }

    /// Resolves the file references in a playlist to absolute URLs. Entries are
    /// usually relative to the playlist's own directory, which is what makes a
    /// playlist survive being moved along with its music.
    static func read(_ url: URL) -> [URL] {
        guard let text = try? String(contentsOf: url, encoding: .utf8)
            ?? String(contentsOf: url, encoding: .isoLatin1)
        else { return [] }

        let base = url.deletingLastPathComponent()
        let format = Format.of(url) ?? .m3u
        var paths: [String] = []

        for rawLine in text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            switch format {
            case .m3u:
                // Comments and the #EXTINF metadata lines are skipped.
                guard !line.hasPrefix("#") else { continue }
                paths.append(line)
            case .pls:
                // Only the FileN= entries name tracks.
                guard line.lowercased().hasPrefix("file"),
                    let separator = line.firstIndex(of: "=")
                else { continue }
                paths.append(String(line[line.index(after: separator)...]))
            }
        }

        return paths.compactMap { path in
            if path.hasPrefix("http://") || path.hasPrefix("https://") { return URL(string: path) }
            if path.hasPrefix("/") { return URL(fileURLWithPath: path) }
            return URL(fileURLWithPath: path, relativeTo: base).standardizedFileURL
        }
    }

    static func write(_ tracks: [Track], to url: URL) throws {
        let format = Format.of(url) ?? .m3u
        var text: String

        switch format {
        case .m3u:
            text = "#EXTM3U\n"
            for track in tracks {
                text += "#EXTINF:\(Int(track.duration.rounded())),\(track.displayName)\n"
                text += track.url.path + "\n"
            }
        case .pls:
            text = "[playlist]\nNumberOfEntries=\(tracks.count)\n"
            for (index, track) in tracks.enumerated() {
                let n = index + 1
                text += "File\(n)=\(track.url.path)\n"
                text += "Title\(n)=\(track.displayName)\n"
                text += "Length\(n)=\(Int(track.duration.rounded()))\n"
            }
            text += "Version=2\n"
        }

        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}
