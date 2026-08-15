import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import WinampSkin

// Decodes a skin and writes every sprite out as a PNG, plus a report of what
// was found, missing, or malformed. When a skin renders wrong, dump it and look
// at the sprites before touching rendering code.
//
//   swift run SkinDump <skin.wsz|directory> [--out <directory>] [--quiet]
//   swift run SkinDump --scan <directory>       report on every skin in a folder

let arguments = Array(CommandLine.arguments.dropFirst())

func usage() -> Never {
    print("usage: SkinDump <skin.wsz|directory> [--out <directory>] [--quiet]")
    print("       SkinDump --scan <directory>")
    exit(2)
}

// MARK: - PNG output

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard
        let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.png.identifier as CFString, 1, nil
        )
    else { return false }
    CGImageDestinationAddImage(destination, image, nil)
    return CGImageDestinationFinalize(destination)
}

// MARK: - Scan mode

func scan(_ directory: String) -> Never {
    let root = URL(fileURLWithPath: directory)
    let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
    let skins = names.filter { $0.lowercased().hasSuffix(".wsz") || $0.lowercased().hasSuffix(".zip") }.sorted()

    guard !skins.isEmpty else {
        print("no .wsz files in \(root.path)")
        exit(1)
    }

    var failures = 0
    var totalWarnings = 0

    for name in skins {
        do {
            let skin = try SkinLoader.load(url: root.appendingPathComponent(name))
            let missing = SkinFile.required.filter { skin.sheets[$0] == nil }
            let spriteCount = skin.sprites.count
            let flag = missing.isEmpty && skin.warnings.isEmpty ? "  " : "! "
            print("\(flag)\(name)")
            print("     sheets \(skin.sheets.count)  sprites \(spriteCount)/\(Sprite.allCases.count)"
                + "  region \(skin.region.isEmpty ? "none" : "\(skin.region.polygons.count) sections")"
                + "  font \(skin.pleditColors.fontName ?? "unset")")
            if !missing.isEmpty {
                print("     missing: \(missing.map(\.rawValue).joined(separator: ", "))")
            }
            for warning in skin.warnings.prefix(4) {
                print("     warn: \(warning)")
            }
            if skin.warnings.count > 4 {
                print("     warn: ...and \(skin.warnings.count - 4) more")
            }
            totalWarnings += skin.warnings.count
        } catch {
            print("X \(name): \(error)")
            failures += 1
        }
    }

    print("")
    print("\(skins.count) skins, \(failures) failed to load, \(totalWarnings) warnings total")
    exit(failures == 0 ? 0 : 1)
}

// MARK: - Argument handling

guard let first = arguments.first else { usage() }

if first == "--scan" {
    guard arguments.count >= 2 else { usage() }
    scan(arguments[1])
}

var skinPath = first
var outputPath = "/tmp/skindump"
var quiet = false

var index = 1
while index < arguments.count {
    switch arguments[index] {
    case "--out":
        guard index + 1 < arguments.count else { usage() }
        outputPath = arguments[index + 1]
        index += 2
    case "--quiet":
        quiet = true
        index += 1
    default:
        usage()
    }
}

// MARK: - Dump

let skin: Skin
do {
    skin = try SkinLoader.load(url: URL(fileURLWithPath: skinPath))
} catch {
    print("error: \(error)")
    exit(1)
}

let output = URL(fileURLWithPath: outputPath)
try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

var written = 0
var failed = 0

for sprite in Sprite.allCases.sorted(by: { $0.rawValue < $1.rawValue }) {
    guard let image = skin.image(sprite) else { failed += 1; continue }
    let url = output.appendingPathComponent("\(sprite.rawValue).png")
    if writePNG(image, to: url) { written += 1 } else { failed += 1 }
}

// The whole sheets too, which is usually what you want to look at first.
let sheetDirectory = output.appendingPathComponent("_sheets")
try? FileManager.default.createDirectory(at: sheetDirectory, withIntermediateDirectories: true)
for (file, image) in skin.sheets {
    _ = writePNG(image, to: sheetDirectory.appendingPathComponent("\(file.rawValue).png"))
}

var report = """
skin: \(skin.name)
sheets: \(skin.sheets.count)
sprites written: \(written)  unavailable: \(failed)
region: \(skin.region.isEmpty ? "none" : skin.region.polygons.map { "\($0.key.rawValue)=\($0.value.count) polygons" }.joined(separator: ", "))
playlist font: \(skin.pleditColors.fontName ?? "unset")
vis background: \(skin.visColors.background)

sheet sizes:
"""
for file in SkinFile.allCases {
    guard let image = skin.sheets[file] else { continue }
    let expected = file.nominalSize.map { " (expected \($0.width)x\($0.height))" } ?? ""
    report += "\n  \(file.rawValue): \(image.width)x\(image.height)\(expected)"
}
report += "\n\nwarnings: \(skin.warnings.count)"
for warning in skin.warnings {
    report += "\n  \(warning)"
}

try? report.write(to: output.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)

if !quiet {
    print(report)
    print("")
    print("wrote \(written) sprites to \(output.path)")
}

exit(0)
