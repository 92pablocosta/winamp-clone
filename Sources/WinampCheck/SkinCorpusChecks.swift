import Foundation
import WinampSkin

/// Loads every skin in `Skins/`, if that directory exists.
///
/// The skins themselves are never committed — they are other people's work, and
/// `.gitignore` keeps them out. So this suite is skipped when the directory is
/// absent rather than failing. When it is present, it is the most valuable
/// check in the project: synthetic bitmaps prove the decoder handles the format,
/// but only real skins prove it handles what people actually made.
func runSkinCorpusChecks(_ check: CheckRunner) {
    let directory = URL(fileURLWithPath: "Skins")
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
        .filter { $0.lowercased().hasSuffix(".wsz") || $0.lowercased().hasSuffix(".zip") }
        .sorted()

    guard !names.isEmpty else {
        print("\u{001B}[1mSkin corpus\u{001B}[0m")
        print("  skipped — no skins in ./Skins")
        return
    }

    check.suite("Skin corpus (\(names.count) skins)") {
        var loaded = 0
        var spriteTotal = 0

        for name in names {
            do {
                let skin = try SkinLoader.load(url: directory.appendingPathComponent(name))
                loaded += 1
                spriteTotal += skin.sprites.count

                // main.bmp is the one sheet no skin omits.
                check.expect(
                    skin.sheets[.main] != nil,
                    "\(name): no main.bmp"
                )
                if let main = skin.sheets[.main] {
                    check.expect(
                        main.width >= 275 && main.height >= 116,
                        "\(name): main.bmp is \(main.width)x\(main.height), under 275x116"
                    )
                }
                // Every sprite that resolved must have real pixels behind it.
                for (sprite, image) in skin.sprites where image.width == 0 || image.height == 0 {
                    check.expect(false, "\(name): \(sprite.rawValue) cropped to nothing")
                }
            } catch {
                check.expect(false, "\(name) failed to load: \(error)")
            }
        }

        check.equal(loaded, names.count, "skins loaded")
        let average = loaded > 0 ? spriteTotal / loaded : 0
        check.expect(
            average > 150,
            "skins resolve \(average) sprites on average, expected more than 150"
        )
    }
}
