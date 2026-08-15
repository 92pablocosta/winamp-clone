import CoreGraphics
import Foundation

/// A BMP decoder written from scratch, because ImageIO will not open several of
/// the variants that 1998-era skins ship.
///
/// Everything decodes to opaque RGBA8. Skin bitmaps have no meaningful alpha:
/// 32-bit skin sheets routinely store zero in the fourth byte, and honouring
/// that would render the entire sheet invisible. Transparency in a classic skin
/// comes from `region.txt`, never from the pixels.
public enum BMPDecoder {
    public enum Failure: Error, CustomStringConvertible {
        case tooSmall
        case notABMP
        case unsupportedHeader(UInt32)
        case unsupportedDepth(UInt16)
        case unsupportedCompression(UInt32, UInt16)
        case badDimensions(Int, Int)
        case truncatedPixelData

        public var description: String {
            switch self {
            case .tooSmall: return "file is too small to be a BMP"
            case .notABMP: return "missing BM signature"
            case .unsupportedHeader(let size): return "unsupported DIB header size \(size)"
            case .unsupportedDepth(let depth): return "unsupported bit depth \(depth)"
            case .unsupportedCompression(let compression, let depth):
                return "unsupported compression \(compression) at \(depth) bpp"
            case .badDimensions(let width, let height): return "bad dimensions \(width)x\(height)"
            case .truncatedPixelData: return "pixel data is truncated"
            }
        }
    }

    /// What a decoded sheet looks like before it becomes a `CGImage`.
    public struct Raster {
        public let width: Int
        public let height: Int
        /// Row-major, top row first, four bytes per pixel, RGBA, alpha always 255.
        public let rgba: [UInt8]

        public func pixel(x: Int, y: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
            let offset = (y * width + x) * 4
            return (rgba[offset], rgba[offset + 1], rgba[offset + 2])
        }
    }

    // MARK: - Entry points

    public static func decode(_ data: Data) throws -> Raster {
        let bytes = [UInt8](data)
        guard bytes.count >= 26 else { throw Failure.tooSmall }
        guard bytes[0] == 0x42, bytes[1] == 0x4D else { throw Failure.notABMP }

        let pixelOffset = Int(u32(bytes, 10))
        let dibSize = u32(bytes, 14)

        let width: Int
        let rawHeight: Int
        let depth: UInt16
        let compression: UInt32
        let paletteEntrySize: Int
        var declaredPaletteCount = 0

        switch dibSize {
        case 12:
            // BITMAPCOREHEADER: 16-bit dimensions, 3-byte palette entries.
            width = Int(Int16(bitPattern: u16(bytes, 18)))
            rawHeight = Int(Int16(bitPattern: u16(bytes, 20)))
            depth = u16(bytes, 24)
            compression = 0
            paletteEntrySize = 3
        case 40, 52, 56, 64, 108, 124:
            width = Int(i32(bytes, 18))
            rawHeight = Int(i32(bytes, 22))
            depth = u16(bytes, 28)
            compression = u32(bytes, 30)
            declaredPaletteCount = Int(u32(bytes, 46))
            paletteEntrySize = 4
        default:
            throw Failure.unsupportedHeader(dibSize)
        }

        // A negative height means the rows are stored top-down.
        let topDown = rawHeight < 0
        let height = abs(rawHeight)
        guard width > 0, height > 0, width <= 20000, height <= 20000 else {
            throw Failure.badDimensions(width, rawHeight)
        }

        let paletteOffset = 14 + Int(dibSize)
        let palette = readPalette(
            bytes,
            offset: paletteOffset,
            entrySize: paletteEntrySize,
            declaredCount: declaredPaletteCount,
            depth: depth,
            pixelDataStart: pixelOffset
        )

        var rgba = [UInt8](repeating: 255, count: width * height * 4)

        switch compression {
        case 0:
            try decodeUncompressed(
                bytes, into: &rgba, pixelOffset: pixelOffset,
                width: width, height: height, depth: depth,
                palette: palette, topDown: topDown, masks: nil
            )
        case 3:
            let masks = readBitfieldMasks(bytes, dibSize: dibSize)
            guard depth == 16 || depth == 32 else {
                throw Failure.unsupportedCompression(compression, depth)
            }
            try decodeUncompressed(
                bytes, into: &rgba, pixelOffset: pixelOffset,
                width: width, height: height, depth: depth,
                palette: palette, topDown: topDown, masks: masks
            )
        case 1 where depth == 8:
            decodeRLE8(
                bytes, into: &rgba, pixelOffset: pixelOffset,
                width: width, height: height, palette: palette, topDown: topDown
            )
        case 2 where depth == 4:
            decodeRLE4(
                bytes, into: &rgba, pixelOffset: pixelOffset,
                width: width, height: height, palette: palette, topDown: topDown
            )
        default:
            throw Failure.unsupportedCompression(compression, depth)
        }

        return Raster(width: width, height: height, rgba: rgba)
    }

    public static func decodeImage(_ data: Data) throws -> CGImage {
        try image(from: decode(data))
    }

    public static func image(from raster: Raster) throws -> CGImage {
        let bytesPerRow = raster.width * 4
        guard
            let provider = CGDataProvider(data: Data(raster.rgba) as CFData),
            let image = CGImage(
                width: raster.width,
                height: raster.height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        else {
            throw Failure.truncatedPixelData
        }
        return image
    }

    // MARK: - Uncompressed rows

    private static func decodeUncompressed(
        _ bytes: [UInt8],
        into rgba: inout [UInt8],
        pixelOffset: Int,
        width: Int,
        height: Int,
        depth: UInt16,
        palette: [(UInt8, UInt8, UInt8)],
        topDown: Bool,
        masks: (r: UInt32, g: UInt32, b: UInt32)?
    ) throws {
        // Rows are padded out to a four-byte boundary.
        let rowBits = width * Int(depth)
        let rowBytes = ((rowBits + 31) / 32) * 4

        guard pixelOffset >= 0, pixelOffset < bytes.count else { throw Failure.truncatedPixelData }

        for row in 0..<height {
            let sourceRow = topDown ? row : (height - 1 - row)
            let rowStart = pixelOffset + sourceRow * rowBytes
            // A sheet that is short by a few rows is common enough that it is
            // not worth failing over; the missing rows stay opaque black.
            guard rowStart >= 0, rowStart + rowBytes <= bytes.count else { continue }

            for column in 0..<width {
                let destination = (row * width + column) * 4
                let colour: (UInt8, UInt8, UInt8)

                switch depth {
                case 1:
                    let bit = (bytes[rowStart + column / 8] >> (7 - UInt8(column % 8))) & 1
                    colour = palette.indices.contains(Int(bit)) ? palette[Int(bit)] : (0, 0, 0)
                case 4:
                    let byte = bytes[rowStart + column / 2]
                    let nibble = Int(column % 2 == 0 ? (byte >> 4) : (byte & 0x0F))
                    colour = palette.indices.contains(nibble) ? palette[nibble] : (0, 0, 0)
                case 8:
                    let index = Int(bytes[rowStart + column])
                    colour = palette.indices.contains(index) ? palette[index] : (0, 0, 0)
                case 16:
                    let value = UInt32(u16(bytes, rowStart + column * 2))
                    if let masks {
                        colour = (
                            scale(value & masks.r, mask: masks.r),
                            scale(value & masks.g, mask: masks.g),
                            scale(value & masks.b, mask: masks.b)
                        )
                    } else {
                        // Default 16-bit layout is 5-5-5.
                        let r = UInt8((value >> 10) & 0x1F) << 3
                        let g = UInt8((value >> 5) & 0x1F) << 3
                        let b = UInt8(value & 0x1F) << 3
                        colour = (r, g, b)
                    }
                case 24:
                    let base = rowStart + column * 3
                    colour = (bytes[base + 2], bytes[base + 1], bytes[base])
                case 32:
                    let base = rowStart + column * 4
                    if let masks {
                        let value = u32(bytes, base)
                        colour = (
                            scale(value & masks.r, mask: masks.r),
                            scale(value & masks.g, mask: masks.g),
                            scale(value & masks.b, mask: masks.b)
                        )
                    } else {
                        colour = (bytes[base + 2], bytes[base + 1], bytes[base])
                    }
                default:
                    throw Failure.unsupportedDepth(depth)
                }

                rgba[destination] = colour.0
                rgba[destination + 1] = colour.1
                rgba[destination + 2] = colour.2
                rgba[destination + 3] = 255
            }
        }
    }

    // MARK: - Run-length encodings

    private static func decodeRLE8(
        _ bytes: [UInt8],
        into rgba: inout [UInt8],
        pixelOffset: Int,
        width: Int,
        height: Int,
        palette: [(UInt8, UInt8, UInt8)],
        topDown: Bool
    ) {
        var cursor = pixelOffset
        var x = 0
        var y = 0

        func put(_ index: Int) {
            guard x < width, y < height else { return }
            let row = topDown ? y : (height - 1 - y)
            let destination = (row * width + x) * 4
            let colour = palette.indices.contains(index) ? palette[index] : (0, 0, 0)
            rgba[destination] = colour.0
            rgba[destination + 1] = colour.1
            rgba[destination + 2] = colour.2
            rgba[destination + 3] = 255
            x += 1
        }

        while cursor + 1 < bytes.count {
            let count = bytes[cursor]
            let value = bytes[cursor + 1]
            cursor += 2

            if count > 0 {
                for _ in 0..<Int(count) { put(Int(value)) }
                continue
            }

            switch value {
            case 0: x = 0; y += 1                      // end of line
            case 1: return                             // end of bitmap
            case 2:                                    // delta
                guard cursor + 1 < bytes.count else { return }
                x += Int(bytes[cursor]); y += Int(bytes[cursor + 1]); cursor += 2
            default:                                   // absolute run
                for offset in 0..<Int(value) {
                    guard cursor + offset < bytes.count else { return }
                    put(Int(bytes[cursor + offset]))
                }
                cursor += Int(value)
                if Int(value) % 2 == 1 { cursor += 1 }  // runs pad to even length
            }
        }
    }

    private static func decodeRLE4(
        _ bytes: [UInt8],
        into rgba: inout [UInt8],
        pixelOffset: Int,
        width: Int,
        height: Int,
        palette: [(UInt8, UInt8, UInt8)],
        topDown: Bool
    ) {
        var cursor = pixelOffset
        var x = 0
        var y = 0

        func put(_ index: Int) {
            guard x < width, y < height else { return }
            let row = topDown ? y : (height - 1 - y)
            let destination = (row * width + x) * 4
            let colour = palette.indices.contains(index) ? palette[index] : (0, 0, 0)
            rgba[destination] = colour.0
            rgba[destination + 1] = colour.1
            rgba[destination + 2] = colour.2
            rgba[destination + 3] = 255
            x += 1
        }

        while cursor + 1 < bytes.count {
            let count = bytes[cursor]
            let value = bytes[cursor + 1]
            cursor += 2

            if count > 0 {
                let high = Int(value >> 4)
                let low = Int(value & 0x0F)
                for step in 0..<Int(count) { put(step % 2 == 0 ? high : low) }
                continue
            }

            switch value {
            case 0: x = 0; y += 1
            case 1: return
            case 2:
                guard cursor + 1 < bytes.count else { return }
                x += Int(bytes[cursor]); y += Int(bytes[cursor + 1]); cursor += 2
            default:
                let runLength = Int(value)
                let byteCount = (runLength + 1) / 2
                for step in 0..<runLength {
                    let byteIndex = cursor + step / 2
                    guard byteIndex < bytes.count else { return }
                    let byte = bytes[byteIndex]
                    put(step % 2 == 0 ? Int(byte >> 4) : Int(byte & 0x0F))
                }
                cursor += byteCount
                if byteCount % 2 == 1 { cursor += 1 }
            }
        }
    }

    // MARK: - Header helpers

    private static func readPalette(
        _ bytes: [UInt8],
        offset: Int,
        entrySize: Int,
        declaredCount: Int,
        depth: UInt16,
        pixelDataStart: Int
    ) -> [(UInt8, UInt8, UInt8)] {
        guard depth <= 8 else { return [] }

        var count = declaredCount
        if count == 0 { count = 1 << Int(depth) }
        // Trust the pixel data offset over the declared count when they disagree.
        if pixelDataStart > offset {
            count = min(count, (pixelDataStart - offset) / entrySize)
        }
        guard count > 0 else { return [] }

        var palette: [(UInt8, UInt8, UInt8)] = []
        palette.reserveCapacity(count)
        for index in 0..<count {
            let base = offset + index * entrySize
            guard base + 2 < bytes.count else { break }
            // Palette entries are stored blue, green, red.
            palette.append((bytes[base + 2], bytes[base + 1], bytes[base]))
        }
        return palette
    }

    private static func readBitfieldMasks(
        _ bytes: [UInt8], dibSize: UInt32
    ) -> (r: UInt32, g: UInt32, b: UInt32) {
        // Headers from V4 onwards carry the masks inline; a plain
        // BITMAPINFOHEADER stores them immediately afterwards.
        let base = dibSize >= 108 ? 14 + 40 : 14 + Int(dibSize)
        let r = u32(bytes, base)
        let g = u32(bytes, base + 4)
        let b = u32(bytes, base + 8)
        if r == 0 && g == 0 && b == 0 {
            return (0x00FF_0000, 0x0000_FF00, 0x0000_00FF)
        }
        return (r, g, b)
    }

    /// Normalises a masked channel to a full byte.
    private static func scale(_ value: UInt32, mask: UInt32) -> UInt8 {
        guard mask != 0 else { return 0 }
        let shift = mask.trailingZeroBitCount
        let width = UInt32(mask >> UInt32(shift)).nonzeroBitCount
        guard width > 0 else { return 0 }
        let raw = (value >> UInt32(shift))
        let maximum = (UInt32(1) << UInt32(width)) - 1
        guard maximum > 0 else { return 0 }
        return UInt8(min(255, raw * 255 / maximum))
    }

    // MARK: - Little-endian reads

    private static func u16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        guard offset + 1 < bytes.count else { return 0 }
        return UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func u32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        guard offset + 3 < bytes.count else { return 0 }
        return UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func i32(_ bytes: [UInt8], _ offset: Int) -> Int32 {
        Int32(bitPattern: u32(bytes, offset))
    }
}
