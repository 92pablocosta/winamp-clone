import Foundation

/// A forgiving INI reader for the plain-text files that ship alongside a skin's
/// bitmaps.
///
/// Forgiving on purpose: these files were written by hand over two decades by
/// people using whatever editor they had. Expect stray whitespace, mixed line
/// endings, comments in three different styles, duplicate keys, and sections
/// that never close.
struct INIFile {
    /// Section name, lowercased, to its key/value pairs with lowercased keys.
    private var sections: [String: [String: String]] = [:]

    init(_ text: String) {
        var current = ""
        for rawLine in text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
        {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            // Comments: ';', '#', and '//' all turn up.
            if let range = line.range(of: "//") { line = String(line[line.startIndex..<range.lowerBound]) }
            if line.hasPrefix(";") || line.hasPrefix("#") { continue }
            line = line.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("["), let close = line.firstIndex(of: "]") {
                current = String(line[line.index(after: line.startIndex)..<close])
                    .trimmingCharacters(in: .whitespaces)
                    .lowercased()
                sections[current] = sections[current] ?? [:]
                continue
            }

            guard let separator = line.firstIndex(of: "=") else { continue }
            let key = line[line.startIndex..<separator]
                .trimmingCharacters(in: .whitespaces)
                .lowercased()
            let value = line[line.index(after: separator)...]
                .trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty else { continue }
            sections[current, default: [:]][key] = value
        }
    }

    func value(_ key: String, in section: String) -> String? {
        sections[section.lowercased()]?[key.lowercased()]
    }

    /// Looks a key up in the named section, then anywhere else. Some skins put
    /// playlist colours outside the section they belong in.
    func valueAnywhere(_ key: String, preferring section: String) -> String? {
        if let found = value(key, in: section) { return found }
        let wanted = key.lowercased()
        for (_, pairs) in sections {
            if let found = pairs[wanted] { return found }
        }
        return nil
    }

    func hasSection(_ name: String) -> Bool {
        sections[name.lowercased()] != nil
    }
}
