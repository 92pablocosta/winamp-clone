import Foundation

/// Small drawing vocabulary shared by every sheet painter.
enum Shapes {
    /// A raised or recessed panel: body fill plus a one-pixel bevel.
    static func panel(_ canvas: inout Canvas, _ rect: Rect, fill: RGB, raised: Bool = true) {
        canvas.fill(rect, fill)
        canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: raised)
    }

    /// A display recess: near-black interior with a dark rim, the way every
    /// readout on the front panel is inset into the body.
    static func recess(_ canvas: inout Canvas, _ rect: Rect) {
        canvas.fill(rect, Palette.display)
        canvas.bevel(rect, light: Palette.bodyLight, dark: Palette.bodyDark, raised: false)
    }

    /// A button face. `pressed` swaps the bevel and darkens the fill, which is
    /// the whole visual difference between the two states of every button in
    /// the skin.
    static func button(_ canvas: inout Canvas, _ rect: Rect, pressed: Bool) {
        canvas.fill(rect, pressed ? Palette.buttonPressed : Palette.button)
        canvas.bevel(
            rect,
            light: Palette.bodyLight,
            dark: Palette.bodyDark,
            raised: !pressed
        )
    }

    static func triangleRight(_ canvas: inout Canvas, x: Int, y: Int, size: Int, color: RGB) {
        for row in 0..<size {
            let distance = min(row, size - 1 - row)
            canvas.hLine(x, y + row, distance + 1, color)
        }
    }

    static func triangleLeft(_ canvas: inout Canvas, x: Int, y: Int, size: Int, color: RGB) {
        for row in 0..<size {
            let distance = min(row, size - 1 - row)
            canvas.hLine(x + (size / 2) - distance, y + row, distance + 1, color)
        }
    }

    static func triangleUp(_ canvas: inout Canvas, x: Int, y: Int, width: Int, color: RGB) {
        let height = (width + 1) / 2
        for row in 0..<height {
            let span = row * 2 + 1
            canvas.hLine(x + (width / 2) - row, y + height - 1 - row, span, color)
        }
    }

    /// The transport glyph for each control button.
    enum Transport {
        case previous, play, pause, stop, next, eject
    }

    static func transportGlyph(
        _ canvas: inout Canvas, _ glyph: Transport, in rect: Rect, color: RGB
    ) {
        let centreX = rect.x + rect.w / 2
        let centreY = rect.y + rect.h / 2

        switch glyph {
        case .play:
            triangleRight(&canvas, x: centreX - 3, y: centreY - 4, size: 9, color: color)
        case .pause:
            canvas.fill(Rect(centreX - 4, centreY - 4, 3, 9), color)
            canvas.fill(Rect(centreX + 1, centreY - 4, 3, 9), color)
        case .stop:
            canvas.fill(Rect(centreX - 4, centreY - 4, 8, 8), color)
        case .previous:
            canvas.fill(Rect(centreX - 5, centreY - 4, 2, 9), color)
            triangleLeft(&canvas, x: centreX - 3, y: centreY - 4, size: 9, color: color)
            triangleLeft(&canvas, x: centreX + 1, y: centreY - 4, size: 9, color: color)
        case .next:
            triangleRight(&canvas, x: centreX - 5, y: centreY - 4, size: 9, color: color)
            triangleRight(&canvas, x: centreX - 1, y: centreY - 4, size: 9, color: color)
            canvas.fill(Rect(centreX + 4, centreY - 4, 2, 9), color)
        case .eject:
            triangleUp(&canvas, x: centreX - 1, y: centreY - 4, width: 9, color: color)
            canvas.fill(Rect(centreX - 4, centreY + 2, 9, 2), color)
        }
    }

    /// Titlebar texture: alternating light rules, the classic way of showing a
    /// window is draggable.
    static func titleTexture(
        _ canvas: inout Canvas, _ rect: Rect, base: RGB, highlight: RGB
    ) {
        canvas.fill(rect, base)
        var y = rect.y + 2
        while y < rect.maxY - 2 {
            canvas.hLine(rect.x, y, rect.w, highlight)
            y += 2
        }
    }
}
