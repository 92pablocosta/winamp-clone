import Foundation
import WinampSkin

func runConfigChecks(_ check: CheckRunner) {
    check.suite("Colour parsing") {
        check.equal(SkinColor(hex: "#FF8040"), SkinColor(255, 128, 64), "six digits with a hash")
        check.equal(SkinColor(hex: "ff8040"), SkinColor(255, 128, 64), "six digits, lowercase")
        check.equal(SkinColor(hex: "#f0a"), SkinColor(255, 0, 170), "three-digit shorthand")
        check.equal(SkinColor(hex: "#00FF00 // green"), SkinColor(0, 255, 0), "trailing comment")
        check.expect(SkinColor(hex: "nonsense") == nil, "garbage is rejected")
        check.expect(SkinColor(hex: "") == nil, "an empty string is rejected")
    }

    check.suite("viscolor.txt") {
        let text = """
            0,0,0,        // background
            24,33,41,     // grid
            """
        let colors = VisColors(parsing: text)
        check.equal(colors.colors.count, 24, "short files are padded to 24 slots")
        check.equal(colors.background, SkinColor(0, 0, 0), "slot 0 is the background")
        check.equal(colors.grid, SkinColor(24, 33, 41), "slot 1 is the grid")
        check.equal(colors.analyzerGradient.count, 16, "the analyzer gradient has 16 steps")
        check.equal(colors.oscilloscope.count, 4, "the oscilloscope has 4 shades")

        let empty = VisColors(parsing: "")
        check.equal(empty.colors.count, 24, "an empty file still yields 24 slots")

        // Values outside a byte must clamp rather than trap.
        let hostile = VisColors(parsing: "999,-40,20\n")
        check.equal(hostile.colors[0], SkinColor(255, 0, 20), "out-of-range values clamp")
    }

    check.suite("pledit.txt") {
        let text = """
            [Text]
            Normal=#00FF00
            Current=#FFFFFF
            NormalBG=#000000
            SelectedBG=#0000C6
            Font=Arial
            """
        let colors = PleditColors(parsing: text)
        check.equal(colors.normal, SkinColor(0, 255, 0), "Normal")
        check.equal(colors.current, SkinColor(255, 255, 255), "Current")
        check.equal(colors.selectedBackground, SkinColor(0, 0, 198), "SelectedBG")
        check.equal(colors.fontName, "Arial", "Font")

        // Real files are inconsistent about case and section placement.
        let sloppy = PleditColors(parsing: "normal=#123456\ncurrent=#abcdef\n")
        check.equal(sloppy.normal, SkinColor(0x12, 0x34, 0x56), "keys outside any section")

        let missing = PleditColors(parsing: "")
        check.equal(missing.normal, PleditColors.default.normal, "an empty file falls back")
    }

    check.suite("region.txt") {
        // Two polygons: a triangle and a square, in one flat point list.
        let text = """
            [Normal]
            NumPoints=3,4
            PointList=0,0,10,0,0,10,20,20,30,20,30,30,20,30
            """
        let region = SkinRegion(parsing: text)
        check.expect(!region.isEmpty, "the region parsed")
        let polygons = region.polygons(for: .normal)
        check.equal(polygons.count, 2, "polygon count")
        check.equal(polygons.first?.points.count, 3, "first polygon vertex count")
        check.equal(polygons.last?.points.count, 4, "second polygon vertex count")
        check.equal(polygons.first?.points.first, CGPoint(x: 0, y: 0), "first vertex")

        // A point list too short for the declared counts must not overrun.
        let truncated = SkinRegion(parsing: "[Normal]\nNumPoints=4\nPointList=0,0,5,5\n")
        check.expect(
            truncated.polygons(for: .normal).isEmpty,
            "a truncated point list yields no polygons rather than reading past the end"
        )

        check.expect(SkinRegion(parsing: "").isEmpty, "an empty region file is empty")
    }
}
