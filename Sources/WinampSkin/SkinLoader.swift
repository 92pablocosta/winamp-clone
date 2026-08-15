import CoreGraphics
import Foundation

/// Turns a `.wsz` archive, a `.zip`, or a plain directory into a `Skin`.
///
/// Loading never throws for content reasons. A skin missing half its sheets, or
/// carrying a corrupt bitmap, still loads: the damage is recorded in
/// `Skin.warnings` and the gaps are filled from the fallback skin. Only a file
/// that cannot be opened or read at all is an error.
public enum SkinLoader {
    public enum Failure: Error, CustomStringConvertible {
        case cannotRead(URL, String)

        public var description: String {
            switch self {
            case .cannotRead(let url, let reason):
                return "cannot read \(url.lastPathComponent): \(reason)"
            }
        }
    }

    // MARK: - Entry points

    public static func load(url: URL, fallback: Skin? = nil) throws -> Skin {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            throw Failure.cannotRead(url, "no such file")
        }

        let name = url.deletingPathExtension().lastPathComponent

        if isDirectory.boolValue {
            return build(members: try readDirectory(url), name: name, fallback: fallback)
        }

        do {
            let archive = try ZipArchive(contentsOf: url)
            let members = archive.readAll { name in
                name.hasSuffix(".bmp") || name.hasSuffix(".txt") || name.hasSuffix(".cur")
            }
            return build(
                members: members,
                name: name,
                fallback: fallback,
                extraWarnings: archive.warnings
            )
        } catch {
            throw Failure.cannotRead(url, String(describing: error))
        }
    }

    private static func readDirectory(_ url: URL) throws -> [String: Data] {
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        var members: [String: Data] = [:]
        for name in names {
            let lower = name.lowercased()
            guard lower.hasSuffix(".bmp") || lower.hasSuffix(".txt") || lower.hasSuffix(".cur")
            else { continue }
            if let data = try? Data(contentsOf: url.appendingPathComponent(name)) {
                members[lower] = data
            }
        }
        return members
    }

    // MARK: - Assembly

    public static func build(
        members: [String: Data],
        name: String,
        fallback: Skin? = nil,
        extraWarnings: [String] = []
    ) -> Skin {
        var warnings = extraWarnings
        var sheets: [SkinFile: CGImage] = [:]

        for file in SkinFile.allCases {
            guard let data = members[file.rawValue] else {
                if SkinFile.required.contains(file) {
                    warnings.append("\(file.rawValue): not in the skin")
                }
                continue
            }
            do {
                let raster = try BMPDecoder.decode(data)
                if let expected = file.nominalSize,
                    raster.width < expected.width || raster.height < expected.height
                {
                    warnings.append(
                        "\(file.rawValue): \(raster.width)x\(raster.height), "
                            + "smaller than the expected \(expected.width)x\(expected.height)"
                    )
                }
                sheets[file] = try BMPDecoder.image(from: raster)
            } catch {
                warnings.append("\(file.rawValue): \(error)")
            }
        }

        // Per-sheet fallback, not per-skin: a skin that ships everything but
        // nums_ex.bmp should use its own art everywhere else.
        if let fallback {
            for (file, image) in fallback.sheets where sheets[file] == nil {
                sheets[file] = image
            }
        }

        var sprites: [Sprite: CGImage] = [:]
        for sprite in Sprite.allCases {
            let rect = sprite.rect
            guard let sheet = sheets[rect.file] else { continue }
            if let cropped = Skin.crop(sheet, to: rect) {
                sprites[sprite] = cropped
            } else {
                warnings.append("\(sprite.rawValue): falls outside \(rect.file.rawValue)")
            }
        }

        let visColors =
            members[SkinConfigFile.viscolor.rawValue]
            .flatMap { VisColors(parsing: decodeText($0)) }
            ?? fallback?.visColors ?? .default

        let pleditColors =
            members[SkinConfigFile.pledit.rawValue]
            .flatMap { PleditColors(parsing: decodeText($0)) }
            ?? fallback?.pleditColors ?? .default

        let region =
            members[SkinConfigFile.region.rawValue]
            .flatMap { SkinRegion(parsing: decodeText($0)) }
            ?? .empty

        return Skin(
            name: name,
            sheets: sheets,
            sprites: sprites,
            visColors: visColors,
            pleditColors: pleditColors,
            region: region,
            warnings: warnings
        )
    }

    /// Skin text files predate UTF-8 being a safe assumption; several are
    /// Windows-1252 and a few are outright mojibake.
    private static func decodeText(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8) { return text }
        if let text = String(data: data, encoding: .windowsCP1252) { return text }
        return String(decoding: data, as: UTF8.self)
    }
}
