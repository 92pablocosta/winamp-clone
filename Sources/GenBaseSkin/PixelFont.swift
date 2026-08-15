import Foundation
import WinampSkin

/// Original glyph designs for the default skin.
///
/// Two typefaces are needed. The marquee font is a 5x5 bitmap inside a 5x6 cell,
/// drawn here as one row of five bits per line. The time display is a
/// seven-segment readout in a 9x13 cell, generated from segment geometry rather
/// than drawn by hand.
enum PixelFont {
    /// Five rows of five bits. `1` is ink.
    static let glyphs: [Character: [String]] = [
        "a": ["01110", "10001", "11111", "10001", "10001"],
        "b": ["11110", "10001", "11110", "10001", "11110"],
        "c": ["01111", "10000", "10000", "10000", "01111"],
        "d": ["11110", "10001", "10001", "10001", "11110"],
        "e": ["11111", "10000", "11110", "10000", "11111"],
        "f": ["11111", "10000", "11110", "10000", "10000"],
        "g": ["01111", "10000", "10011", "10001", "01111"],
        "h": ["10001", "10001", "11111", "10001", "10001"],
        "i": ["11111", "00100", "00100", "00100", "11111"],
        "j": ["00111", "00010", "00010", "10010", "01100"],
        "k": ["10001", "10010", "11100", "10010", "10001"],
        "l": ["10000", "10000", "10000", "10000", "11111"],
        "m": ["10001", "11011", "10101", "10001", "10001"],
        "n": ["10001", "11001", "10101", "10011", "10001"],
        "o": ["01110", "10001", "10001", "10001", "01110"],
        "p": ["11110", "10001", "11110", "10000", "10000"],
        "q": ["01110", "10001", "10101", "10010", "01101"],
        "r": ["11110", "10001", "11110", "10010", "10001"],
        "s": ["01111", "10000", "01110", "00001", "11110"],
        "t": ["11111", "00100", "00100", "00100", "00100"],
        "u": ["10001", "10001", "10001", "10001", "01110"],
        "v": ["10001", "10001", "10001", "01010", "00100"],
        "w": ["10001", "10001", "10101", "11011", "10001"],
        "x": ["10001", "01010", "00100", "01010", "10001"],
        "y": ["10001", "01010", "00100", "00100", "00100"],
        "z": ["11111", "00010", "00100", "01000", "11111"],

        "0": ["01110", "10011", "10101", "11001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00110", "01000", "11111"],
        "3": ["11110", "00001", "00110", "00001", "11110"],
        "4": ["00010", "00110", "01010", "11111", "00010"],
        "5": ["11111", "10000", "11110", "00001", "11110"],
        "6": ["01110", "10000", "11110", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000"],
        "8": ["01110", "10001", "01110", "10001", "01110"],
        "9": ["01110", "10001", "01111", "00001", "01110"],

        " ": ["00000", "00000", "00000", "00000", "00000"],
        ".": ["00000", "00000", "00000", "00000", "00100"],
        ":": ["00000", "00100", "00000", "00100", "00000"],
        ",": ["00000", "00000", "00000", "00100", "01000"],
        "-": ["00000", "00000", "01110", "00000", "00000"],
        "_": ["00000", "00000", "00000", "00000", "11111"],
        "+": ["00000", "00100", "01110", "00100", "00000"],
        "=": ["00000", "01110", "00000", "01110", "00000"],
        "!": ["00100", "00100", "00100", "00000", "00100"],
        "?": ["01110", "10001", "00110", "00000", "00100"],
        "'": ["00100", "00100", "00000", "00000", "00000"],
        "\"": ["01010", "01010", "00000", "00000", "00000"],
        "(": ["00010", "00100", "00100", "00100", "00010"],
        ")": ["01000", "00100", "00100", "00100", "01000"],
        "[": ["00110", "00100", "00100", "00100", "00110"],
        "]": ["01100", "00100", "00100", "00100", "01100"],
        "{": ["00110", "00100", "01100", "00100", "00110"],
        "}": ["01100", "00100", "00110", "00100", "01100"],
        "<": ["00010", "00100", "01000", "00100", "00010"],
        ">": ["01000", "00100", "00010", "00100", "01000"],
        "/": ["00001", "00010", "00100", "01000", "10000"],
        "\\": ["10000", "01000", "00100", "00010", "00001"],
        "^": ["00100", "01010", "00000", "00000", "00000"],
        "&": ["01100", "10000", "01101", "10010", "01101"],
        "%": ["10001", "00010", "00100", "01000", "10001"],
        "#": ["01010", "11111", "01010", "11111", "01010"],
        "@": ["01110", "10011", "10111", "10000", "01110"],
        "*": ["10101", "01110", "11111", "01110", "10101"],
        "\u{2026}": ["00000", "00000", "00000", "00000", "10101"],
        "\u{00E5}": ["00100", "01110", "10001", "11111", "10001"],
        "\u{00F6}": ["01010", "00000", "01110", "10001", "01110"],
        "\u{00E4}": ["01010", "00000", "01110", "10001", "01110"],
    ]

    static func draw(
        _ character: Character, on canvas: inout Canvas, at origin: (x: Int, y: Int), color: RGB
    ) {
        guard let rows = glyphs[character] else { return }
        for (rowIndex, row) in rows.enumerated() {
            for (columnIndex, bit) in row.enumerated() where bit == "1" {
                canvas.set(origin.x + columnIndex, origin.y + rowIndex, color)
            }
        }
    }

    /// Draws a string in the 5x6 marquee font. Used for the labels baked into
    /// button sheets, not for the marquee itself.
    static func drawString(
        _ text: String, on canvas: inout Canvas, at origin: (x: Int, y: Int), color: RGB,
        tracking: Int = 1
    ) {
        var x = origin.x
        for character in text.lowercased() {
            draw(character, on: &canvas, at: (x, origin.y), color: color)
            x += 5 + tracking
        }
    }

    static func width(of text: String, tracking: Int = 1) -> Int {
        max(0, text.count * (5 + tracking) - tracking)
    }

    // MARK: - Seven-segment time display

    /// Segment rectangles inside a 9x13 cell, in the conventional A–G order.
    private static let segments: [Rect] = [
        Rect(2, 0, 6, 2),   // A top
        Rect(7, 1, 2, 5),   // B upper right
        Rect(7, 7, 2, 5),   // C lower right
        Rect(2, 11, 6, 2),  // D bottom
        Rect(0, 7, 2, 5),   // E lower left
        Rect(0, 1, 2, 5),   // F upper left
        Rect(2, 5, 6, 2),   // G middle
    ]

    private static let digitSegments: [[Int]] = [
        [0, 1, 2, 3, 4, 5],     // 0
        [1, 2],                 // 1
        [0, 1, 6, 4, 3],        // 2
        [0, 1, 6, 2, 3],        // 3
        [5, 6, 1, 2],           // 4
        [0, 5, 6, 2, 3],        // 5
        [0, 5, 6, 4, 2, 3],     // 6
        [0, 1, 2],              // 7
        [0, 1, 2, 3, 4, 5, 6],  // 8
        [0, 1, 2, 3, 5, 6],     // 9
    ]

    /// Draws one digit into a 9x13 box. Unlit segments are drawn too, dimly, so
    /// the display reads like a real LED panel rather than floating numbers.
    static func drawDigit(
        _ value: Int, on canvas: inout Canvas, at origin: (x: Int, y: Int),
        on lit: RGB, off unlit: RGB
    ) {
        guard (0...9).contains(value) else { return }
        let active = Set(digitSegments[value])
        for (index, segment) in segments.enumerated() {
            let color = active.contains(index) ? lit : unlit
            canvas.fill(segment.offset(dx: origin.x, dy: origin.y), color)
        }
    }

    /// The minus used by the remaining-time display: the middle segment alone.
    static func drawMinus(
        on canvas: inout Canvas, at origin: (x: Int, y: Int), on lit: RGB, off unlit: RGB
    ) {
        for (index, segment) in segments.enumerated() {
            canvas.fill(segment.offset(dx: origin.x, dy: origin.y), index == 6 ? lit : unlit)
        }
    }

    static func drawBlank(
        on canvas: inout Canvas, at origin: (x: Int, y: Int), off unlit: RGB
    ) {
        for segment in segments {
            canvas.fill(segment.offset(dx: origin.x, dy: origin.y), unlit)
        }
    }
}
