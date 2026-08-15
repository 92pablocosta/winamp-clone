import Foundation

struct RGB: Equatable {
    var r: UInt8
    var g: UInt8
    var b: UInt8

    init(_ r: UInt8, _ g: UInt8, _ b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    /// Mixes towards `other`, `amount` in 0...1.
    func mixed(with other: RGB, _ amount: Double) -> RGB {
        let t = max(0, min(1, amount))
        func lerp(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8(max(0, min(255, Double(a) + (Double(b) - Double(a)) * t)))
        }
        return RGB(lerp(r, other.r), lerp(g, other.g), lerp(b, other.b))
    }

    func scaled(_ factor: Double) -> RGB {
        func clamp(_ value: UInt8) -> UInt8 {
            UInt8(max(0, min(255, Double(value) * factor)))
        }
        return RGB(clamp(r), clamp(g), clamp(b))
    }
}

struct Rect {
    var x: Int
    var y: Int
    var w: Int
    var h: Int

    init(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    var maxX: Int { x + w }
    var maxY: Int { y + h }

    func inset(by amount: Int) -> Rect {
        Rect(x + amount, y + amount, w - amount * 2, h - amount * 2)
    }

    func offset(dx: Int, dy: Int) -> Rect {
        Rect(x + dx, y + dy, w, h)
    }
}

/// A plain software pixel canvas.
///
/// Drawing happens byte by byte rather than through CoreGraphics on purpose:
/// pixel art wants exact control and zero antialiasing, and there is no
/// resampling step anywhere in this pipeline to blur an edge.
struct Canvas {
    let width: Int
    let height: Int
    /// Row-major, top row first, three bytes per pixel.
    private(set) var pixels: [UInt8]

    init(width: Int, height: Int, fill: RGB = RGB(0, 0, 0)) {
        self.width = width
        self.height = height
        self.pixels = [UInt8](repeating: 0, count: width * height * 3)
        self.fill(Rect(0, 0, width, height), fill)
    }

    // MARK: - Primitives

    mutating func set(_ x: Int, _ y: Int, _ color: RGB) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let offset = (y * width + x) * 3
        pixels[offset] = color.r
        pixels[offset + 1] = color.g
        pixels[offset + 2] = color.b
    }

    func get(_ x: Int, _ y: Int) -> RGB {
        guard x >= 0, y >= 0, x < width, y < height else { return RGB(0, 0, 0) }
        let offset = (y * width + x) * 3
        return RGB(pixels[offset], pixels[offset + 1], pixels[offset + 2])
    }

    mutating func fill(_ rect: Rect, _ color: RGB) {
        for y in max(0, rect.y)..<min(height, rect.maxY) {
            for x in max(0, rect.x)..<min(width, rect.maxX) {
                set(x, y, color)
            }
        }
    }

    mutating func outline(_ rect: Rect, _ color: RGB) {
        guard rect.w > 0, rect.h > 0 else { return }
        for x in rect.x..<rect.maxX {
            set(x, rect.y, color)
            set(x, rect.maxY - 1, color)
        }
        for y in rect.y..<rect.maxY {
            set(rect.x, y, color)
            set(rect.maxX - 1, y, color)
        }
    }

    mutating func hLine(_ x: Int, _ y: Int, _ length: Int, _ color: RGB) {
        for step in 0..<max(0, length) { set(x + step, y, color) }
    }

    mutating func vLine(_ x: Int, _ y: Int, _ length: Int, _ color: RGB) {
        for step in 0..<max(0, length) { set(x, y + step, color) }
    }

    /// A one-pixel 3D border: light on two sides, dark on the other two.
    /// `raised` puts the light on the top and left, which is what a button
    /// looks like; inverted, it is a recess.
    mutating func bevel(_ rect: Rect, light: RGB, dark: RGB, raised: Bool = true) {
        let topLeft = raised ? light : dark
        let bottomRight = raised ? dark : light
        hLine(rect.x, rect.y, rect.w, topLeft)
        vLine(rect.x, rect.y, rect.h, topLeft)
        hLine(rect.x, rect.maxY - 1, rect.w, bottomRight)
        vLine(rect.maxX - 1, rect.y, rect.h, bottomRight)
    }

    mutating func verticalGradient(_ rect: Rect, from top: RGB, to bottom: RGB) {
        guard rect.h > 0 else { return }
        for step in 0..<rect.h {
            let t = rect.h == 1 ? 0 : Double(step) / Double(rect.h - 1)
            hLine(rect.x, rect.y + step, rect.w, top.mixed(with: bottom, t))
        }
    }

    mutating func horizontalGradient(_ rect: Rect, from left: RGB, to right: RGB) {
        guard rect.w > 0 else { return }
        for step in 0..<rect.w {
            let t = rect.w == 1 ? 0 : Double(step) / Double(rect.w - 1)
            vLine(rect.x + step, rect.y, rect.h, left.mixed(with: right, t))
        }
    }

    /// A dotted pattern, used for the textured stripes in title bars.
    mutating func stipple(_ rect: Rect, _ color: RGB, spacing: Int = 2) {
        for y in max(0, rect.y)..<min(height, rect.maxY) {
            for x in max(0, rect.x)..<min(width, rect.maxX) where (x + y) % spacing == 0 {
                set(x, y, color)
            }
        }
    }

    mutating func blit(_ source: Canvas, to origin: (x: Int, y: Int)) {
        for y in 0..<source.height {
            for x in 0..<source.width {
                set(origin.x + x, origin.y + y, source.get(x, y))
            }
        }
    }

    // MARK: - BMP output

    /// 24-bit `BI_RGB`, bottom-up, rows padded to a four-byte boundary — the
    /// variant that 188 of 208 bitmaps in a real skin sample turned out to use.
    func bmpData() -> Data {
        let rowBytes = ((width * 3 + 3) / 4) * 4
        let pixelBytes = rowBytes * height
        let offset = 14 + 40

        var data = Data()
        data.reserveCapacity(offset + pixelBytes)

        func append16(_ value: UInt16) {
            data.append(contentsOf: [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)])
        }
        func append32(_ value: UInt32) {
            data.append(contentsOf: [
                UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF),
                UInt8((value >> 16) & 0xFF), UInt8((value >> 24) & 0xFF),
            ])
        }

        data.append(contentsOf: [0x42, 0x4D])  // "BM"
        append32(UInt32(offset + pixelBytes))
        append16(0)
        append16(0)
        append32(UInt32(offset))

        append32(40)  // BITMAPINFOHEADER
        append32(UInt32(bitPattern: Int32(width)))
        append32(UInt32(bitPattern: Int32(height)))
        append16(1)
        append16(24)
        append32(0)  // BI_RGB
        append32(UInt32(pixelBytes))
        append32(2835)  // 72 dpi
        append32(2835)
        append32(0)
        append32(0)

        var rows = [UInt8](repeating: 0, count: pixelBytes)
        for y in 0..<height {
            // Bottom-up storage: the last image row is written first.
            let destinationRow = (height - 1 - y) * rowBytes
            for x in 0..<width {
                let source = (y * width + x) * 3
                let destination = destinationRow + x * 3
                // Stored blue, green, red.
                rows[destination] = pixels[source + 2]
                rows[destination + 1] = pixels[source + 1]
                rows[destination + 2] = pixels[source]
            }
        }
        data.append(contentsOf: rows)
        return data
    }
}
