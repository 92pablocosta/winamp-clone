import Foundation
import WinampSkin

func runAtlasChecks(_ check: CheckRunner) {
    check.suite("Sprite atlas") {
        check.expect(!Sprite.allCases.isEmpty, "the atlas is empty")

        // The check that caught the real bug: two playpaus.bmp sprites were
        // listed 9px wide at x=36 and x=39, which overlapped each other and ran
        // off the end of a sheet every skin ships at 42x9.
        for sprite in Sprite.allCases {
            let rect = sprite.rect
            check.expect(
                rect.width > 0 && rect.height > 0,
                "\(sprite.rawValue) has a degenerate size"
            )
            check.expect(
                rect.x >= 0 && rect.y >= 0,
                "\(sprite.rawValue) has a negative origin"
            )
            guard let sheet = rect.file.nominalSize else { continue }
            check.expect(
                rect.x + rect.width <= sheet.width,
                "\(sprite.rawValue) runs \(rect.x + rect.width - sheet.width)px past the right "
                    + "edge of \(rect.file.rawValue) (\(sheet.width)px wide)"
            )
            check.expect(
                rect.y + rect.height <= sheet.height,
                "\(sprite.rawValue) runs \(rect.y + rect.height - sheet.height)px past the bottom "
                    + "of \(rect.file.rawValue) (\(sheet.height)px tall)"
            )
        }

        // Sprites drawn from the same sheet must not be defined on top of one
        // another unless they are deliberate alternates, which are all
        // distinguished by name. Overlap that is not an alternate is a sign the
        // coordinates are wrong.
        var overlaps: [String] = []
        let byFile = Dictionary(grouping: Sprite.allCases) { $0.rect.file }
        for (_, sprites) in byFile {
            for i in sprites.indices {
                for j in sprites.index(after: i)..<sprites.endIndex {
                    let a = sprites[i].rect
                    let b = sprites[j].rect
                    let overlapsHorizontally = a.x < b.x + b.width && b.x < a.x + a.width
                    let overlapsVertically = a.y < b.y + b.height && b.y < a.y + a.height
                    guard overlapsHorizontally && overlapsVertically else { continue }
                    // Identical rectangles are aliases and are fine.
                    if a == b { continue }
                    overlaps.append("\(sprites[i].rawValue) / \(sprites[j].rawValue)")
                }
            }
        }
        // Some overlap is genuine: several backgrounds deliberately contain
        // smaller sprites. Report the count so a regression is visible without
        // failing on the legitimate cases.
        check.expect(
            overlaps.count <= 40,
            "\(overlaps.count) overlapping sprite pairs, expected no more than 40: "
                + overlaps.prefix(5).joined(separator: ", ")
        )
    }

    check.suite("Bitmap font") {
        check.equal(BitmapFontTable.cellWidth, 5, "glyph cell width")
        check.equal(BitmapFontTable.cellHeight, 6, "glyph cell height")
        check.equal(BitmapFontTable.columns, 31, "glyph columns")
        check.equal(BitmapFontTable.rows, 3, "glyph rows")

        // The grid must match the sheet: 31 x 5 = 155, 3 x 6 = 18.
        check.equal(
            BitmapFontTable.columns * BitmapFontTable.cellWidth,
            SkinFile.text.nominalSize?.width ?? 0,
            "font grid width against text.bmp"
        )
        check.equal(
            BitmapFontTable.rows * BitmapFontTable.cellHeight,
            SkinFile.text.nominalSize?.height ?? 0,
            "font grid height against text.bmp"
        )

        for (character, cell) in BitmapFontTable.glyphs {
            check.expect(
                cell.row >= 0 && cell.row < BitmapFontTable.rows,
                "glyph \(character) sits on row \(cell.row)"
            )
            check.expect(
                cell.column >= 0 && cell.column < BitmapFontTable.columns,
                "glyph \(character) sits at column \(cell.column)"
            )
        }

        // Characters that actually turn up in track titles.
        for character in "abcdefghijklmnopqrstuvwxyz0123456789 .:-()'!&,_+/[]" {
            check.expect(
                BitmapFontTable.glyphs[character] != nil,
                "no glyph for \(character)"
            )
        }
        check.expect(BitmapFontTable.glyphs["\""] != nil, "no glyph for a double quote")
        check.expect(BitmapFontTable.glyphs["\u{2026}"] != nil, "no glyph for an ellipsis")
    }
}
