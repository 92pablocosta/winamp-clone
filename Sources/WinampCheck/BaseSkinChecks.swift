import Foundation
import WinampSkin

/// The default skin has to be the one skin that is perfect: it is the fallback
/// every other skin's gaps are filled from, so a hole in it becomes a hole
/// everywhere.
func runBaseSkinChecks(_ check: CheckRunner) {
    let directory = URL(fileURLWithPath: "Resources/BaseSkin")
    guard FileManager.default.fileExists(atPath: directory.path) else {
        print("\u{001B}[1mBase skin\u{001B}[0m")
        print("  skipped — run `swift run GenBaseSkin` first")
        return
    }

    check.suite("Base skin") {
        guard let skin = try? SkinLoader.load(url: directory) else {
            check.expect(false, "the base skin failed to load")
            return
        }

        // Unlike a skin from the wild, this one must be complete and silent.
        check.equal(skin.warnings.count, 0, "warnings: \(skin.warnings.joined(separator: "; "))")
        check.equal(
            skin.sprites.count, Sprite.allCases.count,
            "every atlas sprite resolves"
        )

        for file in SkinFile.required {
            check.expect(skin.sheets[file] != nil, "\(file.rawValue) is missing")
        }

        // Painted dimensions must equal the atlas's expectations exactly, not
        // merely be large enough.
        for (file, image) in skin.sheets {
            guard let expected = file.nominalSize else { continue }
            check.equal(
                image.width, expected.width, "\(file.rawValue) width"
            )
            check.equal(
                image.height, expected.height, "\(file.rawValue) height"
            )
        }

        // Every glyph the font table names must exist in the sheet.
        for character in BitmapFontTable.glyphs.keys {
            check.expect(skin.glyph(character) != nil, "no glyph rendered for \(character)")
        }

        // The generated viscolor.txt must round-trip to the same 24 slots the
        // parser falls back to, or the file and the code have drifted.
        check.equal(skin.visColors.colors.count, 24, "viscolor slot count")
        check.equal(
            skin.visColors.colors, VisColors.defaults,
            "generated viscolor.txt matches the built-in defaults"
        )

        check.equal(skin.pleditColors.fontName, "Monaco", "playlist font")
    }
}
