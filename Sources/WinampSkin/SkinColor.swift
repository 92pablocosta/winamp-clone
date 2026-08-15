import Foundation

/// A plain 8-bit colour.
///
/// The skin library stays free of AppKit so the command line tools can link it,
/// so colours are carried in this form and converted at the edge.
public struct SkinColor: Sendable, Equatable, Hashable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public static let black = SkinColor(0, 0, 0)
    public static let white = SkinColor(255, 255, 255)

    /// Parses `#RRGGBB`, `RRGGBB`, or the three-digit shorthand. Returns nil for
    /// anything else, so callers can fall back rather than render garbage.
    public init?(hex string: String) {
        var text = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        // Some skins append a stray comment or trailing token.
        if let cut = text.firstIndex(where: { !$0.isHexDigit }) {
            text = String(text[text.startIndex..<cut])
        }

        switch text.count {
        case 6:
            guard let value = UInt32(text, radix: 16) else { return nil }
            self.init(
                UInt8((value >> 16) & 0xFF),
                UInt8((value >> 8) & 0xFF),
                UInt8(value & 0xFF)
            )
        case 3:
            guard let value = UInt32(text, radix: 16) else { return nil }
            // Each nibble doubles, so `f0a` means `ff00aa`.
            let r = UInt8((value >> 8) & 0xF), g = UInt8((value >> 4) & 0xF), b = UInt8(value & 0xF)
            self.init(r << 4 | r, g << 4 | g, b << 4 | b)
        default:
            return nil
        }
    }
}
