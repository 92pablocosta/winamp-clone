import Foundation
import WinampSkin

/// Synthetic bitmaps covering the decoder paths that real skins do not.
///
/// A sample of a dozen skins turned out to be almost entirely 24-bit BI_RGB,
/// with one 8-bit and a handful of 32-bit sheets, and no top-down or run-length
/// encoded sheets at all. Those paths still have to work, because a dozen skins
/// is nothing against a hundred thousand — so they are exercised here instead.
enum BMPBuilder {
    static func build(
        width: Int,
        height: Int,
        bitsPerPixel: Int,
        compression: UInt32 = 0,
        topDown: Bool = false,
        palette: [(UInt8, UInt8, UInt8)] = [],
        pixelData: [UInt8]
    ) -> Data {
        var dib = Data()
        dib.append(le32(40))
        dib.append(le32(UInt32(bitPattern: Int32(width))))
        dib.append(le32(UInt32(bitPattern: Int32(topDown ? -height : height))))
        dib.append(le16(1))
        dib.append(le16(UInt16(bitsPerPixel)))
        dib.append(le32(compression))
        dib.append(le32(UInt32(pixelData.count)))
        dib.append(le32(2835))
        dib.append(le32(2835))
        dib.append(le32(UInt32(palette.count)))
        dib.append(le32(0))

        var paletteBytes = Data()
        for entry in palette {
            paletteBytes.append(contentsOf: [entry.2, entry.1, entry.0, 0])  // stored BGRA
        }

        let offset = 14 + dib.count + paletteBytes.count
        var file = Data()
        file.append(contentsOf: [0x42, 0x4D])  // "BM"
        file.append(le32(UInt32(offset + pixelData.count)))
        file.append(le16(0))
        file.append(le16(0))
        file.append(le32(UInt32(offset)))
        file.append(dib)
        file.append(paletteBytes)
        file.append(contentsOf: pixelData)
        return file
    }

    private static func le16(_ value: UInt16) -> Data {
        Data([UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)])
    }

    private static func le32(_ value: UInt32) -> Data {
        Data([
            UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF), UInt8((value >> 24) & 0xFF),
        ])
    }
}

func runDecoderChecks(_ check: CheckRunner) {
    check.suite("CRC32") {
        // The standard known-answer vector.
        check.equal(
            ZipArchive.checksum(Data("123456789".utf8)),
            0xCBF4_3926,
            "CRC32 of \"123456789\""
        )
    }

    check.suite("BMP decoder") {
        // 2x2, 24-bit, bottom-up. Rows pad to a four-byte boundary, so each
        // two-pixel row occupies eight bytes.
        let bottomUp = BMPBuilder.build(
            width: 2, height: 2, bitsPerPixel: 24,
            pixelData: [
                // Bottom row first: blue, then green.
                0xFF, 0x00, 0x00, /* px */ 0x00, 0xFF, 0x00, /* pad */ 0x00, 0x00,
                // Top row: red, then white.
                0x00, 0x00, 0xFF, /* px */ 0xFF, 0xFF, 0xFF, /* pad */ 0x00, 0x00,
            ]
        )
        if let raster = try? BMPDecoder.decode(bottomUp) {
            check.equal(raster.width, 2, "24-bit width")
            check.equal(raster.height, 2, "24-bit height")
            // Row 0 of the output is the top of the image, which is the last
            // row in the file.
            let topLeft = raster.pixel(x: 0, y: 0)
            check.expect(
                topLeft == (255, 0, 0),
                "24-bit bottom-up: top-left should be red, got \(topLeft)"
            )
            let bottomLeft = raster.pixel(x: 0, y: 1)
            check.expect(
                bottomLeft == (0, 0, 255),
                "24-bit bottom-up: bottom-left should be blue, got \(bottomLeft)"
            )
        } else {
            check.expect(false, "24-bit bottom-up BMP failed to decode")
        }

        // The same image stored top-down, via a negative height.
        let topDown = BMPBuilder.build(
            width: 2, height: 2, bitsPerPixel: 24, topDown: true,
            pixelData: [
                0x00, 0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0x00, 0x00,
                0xFF, 0x00, 0x00, 0x00, 0xFF, 0x00, 0x00, 0x00,
            ]
        )
        if let raster = try? BMPDecoder.decode(topDown) {
            let topLeft = raster.pixel(x: 0, y: 0)
            check.expect(
                topLeft == (255, 0, 0),
                "negative height: top-left should be red, got \(topLeft)"
            )
        } else {
            check.expect(false, "top-down BMP failed to decode")
        }

        // 8-bit indexed.
        let indexed = BMPBuilder.build(
            width: 2, height: 1, bitsPerPixel: 8,
            palette: [(0, 0, 0), (255, 128, 64)],
            pixelData: [0x01, 0x00, 0x00, 0x00]
        )
        if let raster = try? BMPDecoder.decode(indexed) {
            let first = raster.pixel(x: 0, y: 0)
            check.expect(
                first == (255, 128, 64),
                "8-bit indexed: palette entry 1 should be (255,128,64), got \(first)"
            )
        } else {
            check.expect(false, "8-bit indexed BMP failed to decode")
        }

        // 32-bit sheets in real skins store zero in the fourth byte. Honouring
        // that would make the whole sheet invisible, so alpha must be forced.
        let zeroAlpha = BMPBuilder.build(
            width: 1, height: 1, bitsPerPixel: 32,
            pixelData: [0x40, 0x80, 0xFF, 0x00]
        )
        if let raster = try? BMPDecoder.decode(zeroAlpha) {
            check.equal(raster.rgba[3], 255, "32-bit zero alpha is forced opaque")
            let colour = raster.pixel(x: 0, y: 0)
            check.expect(
                colour == (255, 128, 64),
                "32-bit BGRA ordering, got \(colour)"
            )
        } else {
            check.expect(false, "32-bit BMP failed to decode")
        }

        // RLE8: a run of three palette-1 pixels, then end of bitmap.
        let rle = BMPBuilder.build(
            width: 3, height: 1, bitsPerPixel: 8, compression: 1,
            palette: [(0, 0, 0), (10, 20, 30)],
            pixelData: [0x03, 0x01, 0x00, 0x01]
        )
        if let raster = try? BMPDecoder.decode(rle) {
            let middle = raster.pixel(x: 1, y: 0)
            check.expect(
                middle == (10, 20, 30),
                "RLE8 run should fill with palette entry 1, got \(middle)"
            )
        } else {
            check.expect(false, "RLE8 BMP failed to decode")
        }

        // Garbage must be rejected rather than crash.
        check.expect(
            (try? BMPDecoder.decode(Data([0x00, 0x01, 0x02, 0x03]))) == nil,
            "non-BMP data is rejected"
        )
        check.expect(
            (try? BMPDecoder.decode(Data())) == nil,
            "empty data is rejected"
        )
    }
}
