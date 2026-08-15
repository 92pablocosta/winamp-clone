import Foundation
import WinampSkin

/// Painters for each sheet of the default skin.
///
/// Every rectangle here matches the sprite atlas exactly, so a sheet painted by
/// this file and a sheet loaded from a 1999 archive are interchangeable.
enum Sheets {

    // MARK: - main.bmp (275x116)

    static func main() -> Canvas {
        var canvas = Canvas(width: 275, height: 116, fill: Palette.body)

        // Outer case.
        canvas.bevel(Rect(0, 0, 275, 116), light: Palette.bodyLight, dark: Palette.bodyDark)
        canvas.bevel(Rect(1, 1, 273, 114), light: Palette.body, dark: Palette.bodyShadow)

        // The title bar area is overdrawn by titlebar.bmp at runtime, but the
        // background still has to be sensible for skins that omit it.
        Shapes.titleTexture(
            &canvas, Rect(0, 0, 275, 14),
            base: Palette.titleInactive, highlight: Palette.titleInactiveLight
        )

        // Clutter bar, down the left of the display: 10,22 by 8x43.
        Shapes.recess(&canvas, Rect(9, 21, 10, 45))

        // Time display recess, around the digits at 36,26 by 63x13.
        Shapes.recess(&canvas, Rect(33, 23, 69, 19))
        // The colon lives in the background, not in the digit sheet: that is
        // why the four digit cells are spaced 48, 60, 78, 90 with a wider gap
        // in the middle.
        canvas.fill(Rect(72, 30, 2, 2), Palette.led)
        canvas.fill(Rect(72, 35, 2, 2), Palette.led)

        // Visualizer recess, around 24,43 by 76x16.
        Shapes.recess(&canvas, Rect(22, 41, 80, 20))

        // Song title recess, around 111,27 by 154x6.
        Shapes.recess(&canvas, Rect(108, 23, 160, 12))

        // Bitrate and sample rate readouts, at 111,43 and 156,43. The two
        // recesses have to split either side of 156, or the kbps label sits
        // underneath the kHz value.
        Shapes.recess(&canvas, Rect(108, 40, 45, 10))
        Shapes.recess(&canvas, Rect(154, 40, 53, 10))
        PixelFont.drawString("kbps", on: &canvas, at: (129, 42), color: Palette.ledDim, tracking: 0)
        PixelFont.drawString("khz", on: &canvas, at: (176, 42), color: Palette.ledDim, tracking: 0)

        // Mono and stereo lamps sit at 212,41 and are drawn from monoster.bmp.
        Shapes.recess(&canvas, Rect(210, 39, 60, 16))

        // Volume and balance troughs, at 107,57 and 177,57.
        Shapes.recess(&canvas, Rect(106, 56, 70, 15))
        Shapes.recess(&canvas, Rect(176, 56, 40, 15))

        // Equalizer and playlist toggles, at 219,58 and 242,58.
        Shapes.panel(&canvas, Rect(218, 57, 25, 14), fill: Palette.body, raised: false)
        Shapes.panel(&canvas, Rect(241, 57, 25, 14), fill: Palette.body, raised: false)

        // Position bar trough, at 16,72 by 248x10.
        Shapes.recess(&canvas, Rect(15, 71, 250, 12))

        // Transport button well, at 16,88.
        Shapes.panel(&canvas, Rect(15, 87, 116, 20), fill: Palette.bodyShadow, raised: false)
        // Eject sits slightly apart, at 136,89.
        Shapes.panel(&canvas, Rect(135, 88, 24, 18), fill: Palette.bodyShadow, raised: false)

        // Shuffle and repeat, at 164,89 and 210,89.
        Shapes.panel(&canvas, Rect(163, 88, 49, 17), fill: Palette.bodyShadow, raised: false)
        Shapes.panel(&canvas, Rect(209, 88, 30, 17), fill: Palette.bodyShadow, raised: false)

        // The corner that opens the about box.
        canvas.fill(Rect(247, 88, 20, 18), Palette.body)
        PixelFont.drawString("wa", on: &canvas, at: (250, 94), color: Palette.ledDim)

        return canvas
    }

    // MARK: - titlebar.bmp (344x86)

    static func titlebar() -> Canvas {
        var canvas = Canvas(width: 344, height: 86, fill: Palette.body)

        func bar(_ rect: Rect, active: Bool, label: String) {
            Shapes.titleTexture(
                &canvas, rect,
                base: active ? Palette.titleActive : Palette.titleInactive,
                highlight: active ? Palette.titleActiveLight : Palette.titleInactiveLight
            )
            // A clear plate in the middle for the window name.
            let plateWidth = PixelFont.width(of: label) + 8
            let plate = Rect(rect.x + (rect.w - plateWidth) / 2, rect.y + 3, plateWidth, 8)
            canvas.fill(plate, active ? Palette.titleActive : Palette.titleInactive)
            PixelFont.drawString(
                label, on: &canvas, at: (plate.x + 4, plate.y + 2),
                color: active ? Palette.titleText : Palette.bodyLight
            )
        }

        bar(Rect(27, 0, 275, 14), active: true, label: "winamp")
        bar(Rect(27, 15, 275, 14), active: false, label: "winamp")
        bar(Rect(27, 29, 275, 14), active: true, label: "winamp")   // shade, selected
        bar(Rect(27, 42, 275, 14), active: false, label: "winamp")  // shade
        bar(Rect(27, 57, 275, 14), active: true, label: "nullsoft")
        bar(Rect(27, 72, 275, 14), active: false, label: "nullsoft")

        // Window buttons: options, minimize, shade, close. Two states each.
        func windowButton(_ rect: Rect, pressed: Bool, glyph: (inout Canvas, Rect) -> Void) {
            Shapes.button(&canvas, rect, pressed: pressed)
            glyph(&canvas, rect)
        }

        let ink = Palette.buttonGlyph
        for (row, pressed) in [(0, false), (9, true)] {
            windowButton(Rect(0, row, 9, 9), pressed: pressed) { c, r in
                c.hLine(r.x + 2, r.y + 3, 5, ink)
                c.hLine(r.x + 2, r.y + 5, 5, ink)
            }
            windowButton(Rect(9, row, 9, 9), pressed: pressed) { c, r in
                c.hLine(r.x + 2, r.y + 6, 5, ink)
            }
            windowButton(Rect(18, row, 9, 9), pressed: pressed) { c, r in
                c.hLine(r.x + 2, r.y + 2, 5, ink)
                c.hLine(r.x + 2, r.y + 6, 5, ink)
                c.vLine(r.x + 2, r.y + 2, 5, ink)
                c.vLine(r.x + 6, r.y + 2, 5, ink)
            }
        }
        // Shade toggles, in their own rows.
        for (row, pressed) in [(18, false), (27, true)] {
            windowButton(Rect(0, row, 9, 9), pressed: pressed) { c, r in
                c.hLine(r.x + 2, r.y + 4, 5, ink)
                c.hLine(r.x + 3, r.y + 5, 3, ink)
            }
            windowButton(Rect(9, row, 9, 9), pressed: pressed) { c, r in
                c.hLine(r.x + 2, r.y + 4, 5, ink)
                c.hLine(r.x + 3, r.y + 3, 3, ink)
            }
        }

        // Windowshade position bar and its thumbs, at y=36.
        Shapes.recess(&canvas, Rect(0, 36, 17, 7))
        for (x, tint) in [(17, Palette.thumb), (20, Palette.thumb), (23, Palette.thumb)] {
            canvas.fill(Rect(x, 36, 3, 7), tint)
            canvas.bevel(Rect(x, 36, 3, 7), light: Palette.bodyLight, dark: Palette.bodyDark)
        }

        // Clutter bar backgrounds at x=304 and x=312, plus the five lit states.
        for (x, tint) in [(304, Palette.body), (312, Palette.bodyShadow)] {
            canvas.fill(Rect(x, 0, 8, 43), tint)
            canvas.bevel(Rect(x, 0, 8, 43), light: Palette.bodyLight, dark: Palette.bodyDark, raised: false)
            for (index, letter) in ["o", "a", "i", "d", "v"].enumerated() {
                PixelFont.drawString(
                    letter, on: &canvas, at: (x + 2, 3 + index * 8),
                    color: x == 304 ? Palette.buttonGlyph : Palette.bodyLight
                )
            }
        }
        let litStates: [(Int, Int, Int, String)] = [
            (304, 47, 8, "o"), (312, 55, 7, "a"), (320, 62, 7, "i"),
            (328, 69, 8, "d"), (336, 77, 7, "v"),
        ]
        for (x, y, height, letter) in litStates {
            canvas.fill(Rect(x, y, 8, height), Palette.bodyShadow)
            PixelFont.drawString(letter, on: &canvas, at: (x + 2, y + 1), color: Palette.led)
        }

        return canvas
    }

    // MARK: - cbuttons.bmp (136x36)

    static func cbuttons() -> Canvas {
        var canvas = Canvas(width: 136, height: 36, fill: Palette.body)

        let controls: [(Int, Int, Shapes.Transport)] = [
            (0, 23, .previous), (23, 23, .play), (46, 23, .pause),
            (69, 23, .stop), (92, 23, .next),
        ]
        for (x, width, glyph) in controls {
            for (y, pressed) in [(0, false), (18, true)] {
                let rect = Rect(x, y, width, 18)
                Shapes.button(&canvas, rect, pressed: pressed)
                Shapes.transportGlyph(
                    &canvas, glyph, in: rect,
                    color: pressed ? Palette.buttonGlyphPressed : Palette.buttonGlyph
                )
            }
        }
        for (y, pressed) in [(0, false), (16, true)] {
            let rect = Rect(114, y, 22, 16)
            Shapes.button(&canvas, rect, pressed: pressed)
            Shapes.transportGlyph(
                &canvas, .eject, in: rect,
                color: pressed ? Palette.buttonGlyphPressed : Palette.buttonGlyph
            )
        }
        return canvas
    }

    // MARK: - shufrep.bmp (92x85)

    static func shufrep() -> Canvas {
        var canvas = Canvas(width: 92, height: 85, fill: Palette.body)

        // Repeat occupies the left column, shuffle the right; four states each,
        // stacked as off, off-pressed, on, on-pressed.
        let states: [(Int, Bool, Bool)] = [(0, false, false), (15, false, true), (30, true, false), (45, true, true)]

        for (y, on, pressed) in states {
            let repeatRect = Rect(0, y, 28, 15)
            Shapes.button(&canvas, repeatRect, pressed: pressed)
            let repeatInk = on ? Palette.led : Palette.buttonGlyph
            PixelFont.drawString("rep", on: &canvas, at: (repeatRect.x + 4, repeatRect.y + 5), color: repeatInk, tracking: 0)

            let shuffleRect = Rect(28, y, 47, 15)
            Shapes.button(&canvas, shuffleRect, pressed: pressed)
            let shuffleInk = on ? Palette.led : Palette.buttonGlyph
            PixelFont.drawString("shuffle", on: &canvas, at: (shuffleRect.x + 4, shuffleRect.y + 5), color: shuffleInk, tracking: 0)
        }

        // Equalizer and playlist toggles: two columns, four states each.
        let toggles: [(Int, Int, Bool, String)] = [
            (0, 61, false, "eq"), (0, 73, true, "eq"),
            (46, 61, false, "eq"), (46, 73, true, "eq"),
            (23, 61, false, "pl"), (23, 73, true, "pl"),
            (69, 61, false, "pl"), (69, 73, true, "pl"),
        ]
        for (x, y, lit, label) in toggles {
            let rect = Rect(x, y, 23, 12)
            Shapes.button(&canvas, rect, pressed: x >= 46)
            PixelFont.drawString(
                label, on: &canvas, at: (rect.x + 5, rect.y + 3),
                color: lit ? Palette.led : Palette.buttonGlyph
            )
        }

        return canvas
    }

    // MARK: - posbar.bmp (307x10)

    static func posbar() -> Canvas {
        var canvas = Canvas(width: 307, height: 10, fill: Palette.body)

        // Trough.
        canvas.fill(Rect(0, 0, 248, 10), Palette.body)
        Shapes.recess(&canvas, Rect(0, 3, 248, 4))

        // Two thumb states.
        for x in [248, 278] {
            let rect = Rect(x, 0, 29, 10)
            canvas.fill(rect, x == 248 ? Palette.thumb : Palette.thumbPressed)
            canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: x == 248)
            // Grip lines.
            for offset in [10, 14, 18] {
                canvas.vLine(rect.x + offset, rect.y + 2, 6, Palette.bodyDark)
            }
        }
        return canvas
    }

    // MARK: - volume.bmp (68x433) and balance.bmp (47x433)

    /// Both sliders are a vertical film strip of 28 frames, 15px each, showing
    /// the track filling up. The thumbs live below the strip.
    static func volume() -> Canvas {
        var canvas = Canvas(width: 68, height: 433, fill: Palette.body)

        for frame in 0..<28 {
            let y = frame * 15
            let rect = Rect(0, y, 68, 15)
            canvas.fill(rect, Palette.body)
            Shapes.recess(&canvas, Rect(2, y + 4, 64, 7))
            let filled = Int(Double(frame) / 27.0 * 60.0)
            for step in 0..<filled {
                // Green climbing into amber as it approaches full.
                let t = Double(step) / 60.0
                let color = Palette.eqLow.mixed(with: Palette.eqMid, t)
                canvas.vLine(4 + step, y + 5, 5, color)
            }
        }

        thumbs(&canvas, y: 422)
        return canvas
    }

    static func balance() -> Canvas {
        var canvas = Canvas(width: 47, height: 433, fill: Palette.body)

        for frame in 0..<28 {
            let y = frame * 15
            canvas.fill(Rect(9, y, 38, 15), Palette.body)
            Shapes.recess(&canvas, Rect(11, y + 4, 34, 7))
            // Frames are indexed by distance from centre, not by absolute
            // position: frame 0 is centred and frame 27 is hard over. The sheet
            // cannot know which way the balance is leaning, so the indicator
            // grows symmetrically out of the middle.
            let centre = 28
            let reach = Int(Double(frame) / 27.0 * 15.0)
            if reach > 0 {
                canvas.fill(Rect(centre - reach, y + 5, reach * 2, 5), Palette.eqLow)
            }
            canvas.vLine(centre, y + 4, 7, Palette.ledDim)
        }

        thumbs(&canvas, y: 422)
        return canvas
    }

    private static func thumbs(_ canvas: inout Canvas, y: Int) {
        for (x, fill) in [(0, Palette.thumbPressed), (15, Palette.thumb)] {
            let rect = Rect(x, y, 14, 11)
            canvas.fill(rect, fill)
            canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: x == 15)
            canvas.vLine(rect.x + 6, rect.y + 2, 7, Palette.bodyDark)
        }
    }

    // MARK: - monoster.bmp (56x24)

    static func monoster() -> Canvas {
        var canvas = Canvas(width: 56, height: 24, fill: Palette.display)
        // Row 0 is the lit pair, row 1 the unlit pair. Stereo occupies the
        // left 29 pixels, mono the remaining 27.
        for (y, lit) in [(0, true), (12, false)] {
            let color = lit ? Palette.lampOn : Palette.lampOff
            PixelFont.drawString("stereo", on: &canvas, at: (1, y + 3), color: color, tracking: 0)
            PixelFont.drawString("mono", on: &canvas, at: (31, y + 3), color: color, tracking: 0)
        }
        return canvas
    }

    // MARK: - playpaus.bmp (42x9)

    static func playpaus() -> Canvas {
        var canvas = Canvas(width: 42, height: 9, fill: Palette.display)

        // Three 9px status indicators, then two 3px work indicators.
        Shapes.triangleRight(&canvas, x: 2, y: 1, size: 7, color: Palette.led)
        canvas.fill(Rect(11, 1, 2, 7), Palette.led)
        canvas.fill(Rect(14, 1, 2, 7), Palette.led)
        canvas.fill(Rect(20, 2, 5, 5), Palette.led)

        canvas.fill(Rect(36, 0, 3, 9), Palette.display)
        canvas.fill(Rect(39, 1, 3, 7), Palette.ledDim)

        return canvas
    }

    // MARK: - numbers.bmp (99x13) and nums_ex.bmp (108x13)

    static func numbers(extended: Bool) -> Canvas {
        let width = extended ? 108 : 99
        var canvas = Canvas(width: width, height: 13, fill: Palette.display)

        for digit in 0...9 {
            PixelFont.drawDigit(
                digit, on: &canvas, at: (digit * 9, 0),
                on: Palette.led, off: Palette.display
            )
        }

        if extended {
            // nums_ex adds an explicit blank and minus after the digits.
            PixelFont.drawBlank(on: &canvas, at: (90, 0), off: Palette.display)
            PixelFont.drawMinus(on: &canvas, at: (99, 0), on: Palette.led, off: Palette.display)
        }
        // In the plain sheet the minus is the middle segment of the "2" cell and
        // the blank is the unlit middle of the "1" cell, which the seven-segment
        // rendering above already produces.

        return canvas
    }

    // MARK: - text.bmp (155x18)

    static func text() -> Canvas {
        var canvas = Canvas(width: 155, height: 18, fill: Palette.display)

        // Painted straight from the atlas table, so the sheet and the parser
        // can never disagree about where a character lives.
        for (character, cell) in BitmapFontTable.glyphs {
            let x = cell.column * BitmapFontTable.cellWidth
            let y = cell.row * BitmapFontTable.cellHeight
            PixelFont.draw(character, on: &canvas, at: (x, y), color: Palette.led)
        }
        return canvas
    }

    // MARK: - eqmain.bmp (275x315)

    static func eqmain() -> Canvas {
        var canvas = Canvas(width: 275, height: 315, fill: Palette.body)

        // The equalizer window background.
        canvas.fill(Rect(0, 0, 275, 116), Palette.body)
        canvas.bevel(Rect(0, 0, 275, 116), light: Palette.bodyLight, dark: Palette.bodyDark)
        Shapes.titleTexture(
            &canvas, Rect(0, 0, 275, 14),
            base: Palette.titleInactive, highlight: Palette.titleInactiveLight
        )
        // Preamp and the ten bands. Each recess wraps its slider exactly: the
        // sliders are 14x63 at y=38, so anything larger leaves bare backing
        // showing beside the thumb.
        Shapes.recess(&canvas, Rect(20, 37, 16, 65))
        for band in 0..<10 {
            Shapes.recess(&canvas, Rect(77 + band * 18, 37, 16, 65))
        }
        // The response graph.
        Shapes.recess(&canvas, Rect(86, 17, 113, 19))

        // Close button, two states, at y=116 and y=125.
        for (y, pressed) in [(116, false), (125, true)] {
            let rect = Rect(0, y, 9, 9)
            Shapes.button(&canvas, rect, pressed: pressed)
            canvas.hLine(rect.x + 2, rect.y + 4, 5, Palette.buttonGlyph)
        }

        // On and Auto toggles, four states each across the row at y=119.
        let onStates: [(Int, Bool, Bool)] = [
            (10, false, false), (69, true, false), (128, false, true), (187, true, true),
        ]
        for (x, lit, pressed) in onStates {
            let rect = Rect(x, 119, 26, 12)
            Shapes.button(&canvas, rect, pressed: pressed)
            PixelFont.drawString(
                "on", on: &canvas, at: (rect.x + 7, rect.y + 3),
                color: lit ? Palette.led : Palette.buttonGlyph
            )
        }
        let autoStates: [(Int, Bool, Bool)] = [
            (36, false, false), (95, true, false), (154, false, true), (213, true, true),
        ]
        for (x, lit, pressed) in autoStates {
            let rect = Rect(x, 119, 32, 12)
            Shapes.button(&canvas, rect, pressed: pressed)
            PixelFont.drawString(
                "auto", on: &canvas, at: (rect.x + 5, rect.y + 3),
                color: lit ? Palette.led : Palette.buttonGlyph
            )
        }

        // Title bars for the equalizer window, selected at y=134 and plain at 149.
        Shapes.titleTexture(
            &canvas, Rect(0, 134, 275, 14),
            base: Palette.titleActive, highlight: Palette.titleActiveLight
        )
        PixelFont.drawString("equalizer", on: &canvas, at: (108, 138), color: Palette.titleText)
        Shapes.titleTexture(
            &canvas, Rect(0, 149, 275, 14),
            base: Palette.titleInactive, highlight: Palette.titleInactiveLight
        )
        PixelFont.drawString("equalizer", on: &canvas, at: (108, 153), color: Palette.bodyLight)

        // Slider thumbs, at (0,164) and (0,176).
        for (y, pressed) in [(164, false), (176, true)] {
            let rect = Rect(0, y, 11, 11)
            canvas.fill(rect, pressed ? Palette.thumbPressed : Palette.thumb)
            canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: !pressed)
            canvas.hLine(rect.x + 2, rect.y + 5, 7, Palette.bodyDark)
        }

        // The band-position film strip at (13,164), 209x129: a green to red
        // ramp read at a different offset for each slider position.
        for row in 0..<129 {
            let t = Double(row) / 128.0
            let color =
                t < 0.5
                ? Palette.eqLow.mixed(with: Palette.eqMid, t * 2)
                : Palette.eqMid.mixed(with: Palette.eqHigh, (t - 0.5) * 2)
            canvas.hLine(13, 164 + row, 209, color.scaled(0.35))
            // A lit core down the middle of each of the fourteen columns.
            for column in 0..<14 {
                canvas.hLine(13 + column * 15 + 4, 164 + row, 7, color)
            }
        }

        // Presets button, two states, at (224,164) and (224,176).
        for (y, pressed) in [(164, false), (176, true)] {
            let rect = Rect(224, y, 44, 12)
            Shapes.button(&canvas, rect, pressed: pressed)
            PixelFont.drawString("presets", on: &canvas, at: (rect.x + 3, rect.y + 3), color: Palette.buttonGlyph, tracking: 0)
        }

        // Response graph background at (0,294) and its colour column at (115,294).
        canvas.fill(Rect(0, 294, 113, 19), Palette.display)
        for row in 0..<19 {
            canvas.hLine(0, 294 + row, 113, row % 6 == 0 ? Palette.displayEdge : Palette.display)
        }
        for row in 0..<19 {
            let t = Double(row) / 18.0
            let color =
                t < 0.5
                ? Palette.eqHigh.mixed(with: Palette.eqMid, t * 2)
                : Palette.eqMid.mixed(with: Palette.eqLow, (t - 0.5) * 2)
            canvas.set(115, 294 + row, color)
        }
        // Preamp line at (0,314), one pixel tall.
        canvas.hLine(0, 314, 113, Palette.ledDim)

        // Fallback maximize glyph the loader reads from (254,152).
        canvas.fill(Rect(254, 152, 9, 9), Palette.button)
        canvas.bevel(Rect(254, 152, 9, 9), light: Palette.bodyLight, dark: Palette.bodyDark)

        return canvas
    }

    // MARK: - eq_ex.bmp (275x56)

    static func eqEx() -> Canvas {
        var canvas = Canvas(width: 275, height: 56, fill: Palette.body)

        Shapes.titleTexture(
            &canvas, Rect(0, 0, 275, 14),
            base: Palette.titleActive, highlight: Palette.titleActiveLight
        )
        PixelFont.drawString("equalizer", on: &canvas, at: (30, 4), color: Palette.titleText)
        Shapes.titleTexture(
            &canvas, Rect(0, 15, 275, 14),
            base: Palette.titleInactive, highlight: Palette.titleInactiveLight
        )
        PixelFont.drawString("equalizer", on: &canvas, at: (30, 19), color: Palette.bodyLight)

        // Six 3x7 slider pieces: volume left/centre/right then balance.
        for (index, x) in [1, 4, 7, 11, 14, 17].enumerated() {
            let rect = Rect(x, 30, 3, 7)
            canvas.fill(rect, index < 3 ? Palette.thumb : Palette.thumbPressed)
            canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark)
        }

        // Maximize, minimize and close, at x=1 and x=11 over two rows.
        let ink = Palette.buttonGlyph
        for (x, y, glyph) in [(1, 38, "max"), (1, 47, "min"), (11, 38, "close"), (11, 47, "close")] {
            let rect = Rect(x, y, 9, 9)
            Shapes.button(&canvas, rect, pressed: y == 47)
            switch glyph {
            case "max": canvas.hLine(rect.x + 2, rect.y + 3, 5, ink)
            case "min": canvas.hLine(rect.x + 2, rect.y + 6, 5, ink)
            default:
                canvas.hLine(rect.x + 2, rect.y + 2, 5, ink)
                canvas.hLine(rect.x + 2, rect.y + 6, 5, ink)
            }
        }

        return canvas
    }

    // MARK: - pledit.bmp (280x186)

    static func pledit() -> Canvas {
        var canvas = Canvas(width: 280, height: 186, fill: Palette.body)

        // Two title rows: selected at y=0, plain at y=21. Each row is a left
        // corner, a centred title plate, a tile, and a right corner.
        for (y, active) in [(0, true), (21, false)] {
            let base = active ? Palette.titleActive : Palette.titleInactive
            let highlight = active ? Palette.titleActiveLight : Palette.titleInactiveLight
            Shapes.titleTexture(&canvas, Rect(0, y, 25, 20), base: base, highlight: highlight)
            Shapes.titleTexture(&canvas, Rect(26, y, 100, 20), base: base, highlight: highlight)
            PixelFont.drawString(
                "playlist", on: &canvas, at: (44, y + 6),
                color: active ? Palette.titleText : Palette.bodyLight
            )
            Shapes.titleTexture(&canvas, Rect(127, y, 25, 20), base: base, highlight: highlight)
            Shapes.titleTexture(&canvas, Rect(153, y, 25, 20), base: base, highlight: highlight)
        }

        // Edge tiles: left at (0,42) 12x29, right at (31,42) 20x29.
        canvas.fill(Rect(0, 42, 12, 29), Palette.body)
        canvas.vLine(0, 42, 29, Palette.bodyLight)
        canvas.vLine(11, 42, 29, Palette.bodyDark)
        canvas.fill(Rect(31, 42, 20, 29), Palette.body)
        canvas.vLine(31, 42, 29, Palette.bodyLight)
        canvas.vLine(50, 42, 29, Palette.bodyDark)

        // Bottom tile and corners.
        canvas.fill(Rect(179, 0, 25, 38), Palette.body)
        canvas.fill(Rect(0, 72, 125, 38), Palette.body)
        canvas.bevel(Rect(0, 72, 125, 38), light: Palette.bodyLight, dark: Palette.bodyDark)
        canvas.fill(Rect(126, 72, 150, 38), Palette.body)
        canvas.bevel(Rect(126, 72, 150, 38), light: Palette.bodyLight, dark: Palette.bodyDark)

        // The secondary visualizer panel at (205,0) 75x38.
        Shapes.recess(&canvas, Rect(205, 0, 75, 38))

        // Windowshade pieces.
        Shapes.titleTexture(&canvas, Rect(72, 42, 25, 14), base: Palette.titleInactive, highlight: Palette.titleInactiveLight)
        Shapes.titleTexture(&canvas, Rect(72, 57, 25, 14), base: Palette.titleInactive, highlight: Palette.titleInactiveLight)
        Shapes.titleTexture(&canvas, Rect(99, 42, 50, 14), base: Palette.titleActive, highlight: Palette.titleActiveLight)
        Shapes.titleTexture(&canvas, Rect(99, 57, 50, 14), base: Palette.titleInactive, highlight: Palette.titleInactiveLight)

        // Scroll handle, two states at (52,53) and (61,53).
        for (x, pressed) in [(52, false), (61, true)] {
            let rect = Rect(x, 53, 8, 18)
            canvas.fill(rect, pressed ? Palette.thumbPressed : Palette.thumb)
            canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: !pressed)
        }

        // Small window buttons on the title row.
        let ink = Palette.buttonGlyph
        for (x, y) in [(52, 42), (62, 42), (150, 42)] {
            let rect = Rect(x, y, 9, 9)
            Shapes.button(&canvas, rect, pressed: true)
            canvas.hLine(rect.x + 2, rect.y + 4, 5, ink)
        }

        // The five menus along the bottom. Each entry is a 22x18 button in two
        // states, laid out in the columns the atlas expects.
        let menuButtons: [(Int, Int, String)] = [
            (0, 111, "url"), (0, 130, "dir"), (0, 149, "file"),
            (54, 111, "all"), (54, 130, "crop"), (54, 149, "sel"), (54, 168, "misc"),
            (104, 111, "inv"), (104, 130, "zero"), (104, 149, "all"),
            (154, 111, "sort"), (154, 130, "info"), (154, 149, "opts"),
            (204, 111, "new"), (204, 130, "save"), (204, 149, "load"),
        ]
        for (x, y, label) in menuButtons {
            for (offset, pressed) in [(0, false), (23, true)] {
                let rect = Rect(x + offset, y, 22, 18)
                Shapes.button(&canvas, rect, pressed: pressed)
                PixelFont.drawString(
                    String(label.prefix(3)), on: &canvas,
                    at: (rect.x + 2, rect.y + 6), color: Palette.buttonGlyph, tracking: 0
                )
            }
        }

        // The five menu buttons are part of the window's bottom corners, not
        // separate sprites: the bottom-left corner starts at (0,72) and the
        // bottom-right at (126,72), and the buttons sit 20 rows into them.
        for (x, label) in [(11, "add"), (40, "rem"), (69, "sel"), (98, "misc")] {
            let button = Rect(x, 92, 22, 18)
            Shapes.button(&canvas, button, pressed: false)
            PixelFont.drawString(
                label, on: &canvas, at: (button.x + 1, button.y + 6),
                color: Palette.buttonGlyph, tracking: 0
            )
        }
        let listButton = Rect(243, 92, 22, 18)
        Shapes.button(&canvas, listButton, pressed: false)
        PixelFont.drawString(
            "list", on: &canvas, at: (listButton.x + 1, listButton.y + 6),
            color: Palette.buttonGlyph, tracking: 0
        )

        // Close buttons, in the top-right corner of both title rows.
        for cornerY in [0, 21] {
            let close = Rect(167, cornerY + 3, 9, 9)
            Shapes.button(&canvas, close, pressed: false)
            canvas.hLine(close.x + 2, close.y + 4, 5, Palette.buttonGlyph)
        }

        // Resize grip, at the very corner of the bottom-right piece.
        for step in 0..<5 {
            let offset = step * 3
            canvas.hLine(268 - offset, 104 + offset, 6, Palette.bodyLight)
            canvas.hLine(268 - offset, 105 + offset, 6, Palette.bodyDark)
        }

        // The vertical rules beside each menu.
        for (x, height) in [(48, 54), (100, 72), (150, 54), (200, 54), (250, 54)] {
            canvas.fill(Rect(x, 111, 3, height), Palette.body)
            canvas.vLine(x, 111, height, Palette.bodyLight)
            canvas.vLine(x + 2, 111, height, Palette.bodyDark)
        }

        return canvas
    }
}

extension Sheets {
    /// The application icon. Our own art, in the same palette as the skin: a
    /// player face with a lit display and a spectrum reading across it.
    static func appIcon(size: Int = 1024) -> Canvas {
        var canvas = Canvas(width: size, height: size, fill: Palette.body)
        let unit = size / 32

        // Rounded-ish body with a bevel, inset from the edges the way macOS
        // icons sit inside their bounding square.
        let body = Rect(unit * 2, unit * 3, size - unit * 4, size - unit * 6)
        canvas.fill(Rect(0, 0, size, size), RGB(0, 0, 0))
        canvas.verticalGradient(body, from: Palette.bodyLight, to: Palette.body)
        for inset in 0..<(unit / 2) {
            canvas.outline(body.inset(by: inset), Palette.bodyDark)
        }

        // Display panel.
        let display = Rect(body.x + unit * 2, body.y + unit * 2, body.w - unit * 4, unit * 9)
        canvas.fill(display, Palette.display)
        for inset in 0..<max(1, unit / 4) {
            canvas.outline(display.inset(by: inset), Palette.bodyDark)
        }

        // A spectrum reading across the display, tallest in the bass.
        let bars = 14
        let barWidth = display.w / (bars + 1)
        for bar in 0..<bars {
            let falloff = 1.0 - Double(bar) / Double(bars)
            let height = Int(Double(display.h - unit) * (0.25 + 0.7 * falloff * falloff))
            let x = display.x + barWidth / 2 + bar * barWidth
            let top = display.maxY - unit / 2 - height
            for row in 0..<height {
                let t = Double(row) / Double(max(1, height))
                canvas.hLine(
                    x, top + row, barWidth - unit / 4,
                    Palette.eqLow.mixed(with: Palette.eqMid, 1 - t)
                )
            }
        }

        // Transport row: a big play triangle flanked by skip bars.
        let glyphY = display.maxY + unit * 3
        let glyphSize = unit * 7
        Shapes.triangleRight(
            &canvas, x: size / 2 - glyphSize / 3, y: glyphY, size: glyphSize,
            color: Palette.led
        )
        canvas.fill(Rect(size / 2 - glyphSize, glyphY + glyphSize / 3, unit, glyphSize / 3), Palette.buttonGlyph)
        canvas.fill(Rect(size / 2 + glyphSize, glyphY + glyphSize / 3, unit, glyphSize / 3), Palette.buttonGlyph)

        return canvas
    }
}
