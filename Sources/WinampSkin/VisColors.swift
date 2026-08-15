import Foundation

/// The twenty-four colours in `viscolor.txt` that drive the visualizer.
///
/// The file is a list of `r,g,b` triples, one per line, decimal, usually with a
/// trailing comment naming the slot. Short or malformed files are padded from
/// the defaults so a visualizer always has something to draw with.
public struct VisColors: Sendable, Equatable {
    public let colors: [SkinColor]

    public static let slotCount = 24

    public init(colors: [SkinColor]) {
        var padded = colors
        let fallback = Self.defaults
        if padded.count < Self.slotCount {
            padded.append(contentsOf: fallback[padded.count..<Self.slotCount])
        }
        self.colors = Array(padded.prefix(Self.slotCount))
    }

    // MARK: - Named slots

    /// Slot 0: the background the visualizer clears to.
    public var background: SkinColor { colors[0] }

    /// Slot 1: the dotted grid drawn over the background.
    public var grid: SkinColor { colors[1] }

    /// Slots 2 through 17: the analyzer bar gradient, bottom to top.
    public var analyzerGradient: ArraySlice<SkinColor> { colors[2...17] }

    /// Slot 18: the peak marker that falls back down after each hit.
    public var analyzerPeak: SkinColor { colors[18] }

    /// Slots 19 through 22: the oscilloscope trace, brightest first.
    public var oscilloscope: ArraySlice<SkinColor> { colors[19...22] }

    // MARK: - Parsing

    public init(parsing text: String) {
        var parsed: [SkinColor] = []
        for rawLine in text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            var line = String(rawLine)
            // Slot names sit behind a comment marker on most lines.
            for marker in ["//", ";", "#"] {
                if let range = line.range(of: marker) {
                    line = String(line[line.startIndex..<range.lowerBound])
                }
            }
            let parts = line.split(separator: ",")
            guard parts.count >= 3 else { continue }
            let values = parts.prefix(3).compactMap {
                Int($0.trimmingCharacters(in: .whitespaces))
            }
            guard values.count == 3 else { continue }
            parsed.append(
                SkinColor(
                    UInt8(clamping: values[0]),
                    UInt8(clamping: values[1]),
                    UInt8(clamping: values[2])
                )
            )
            if parsed.count == Self.slotCount { break }
        }
        self.init(colors: parsed)
    }

    /// A green-on-black ramp in the spirit of the classic default, used when a
    /// skin ships no `viscolor.txt` or ships a broken one.
    public static let defaults: [SkinColor] = {
        var colors: [SkinColor] = [
            SkinColor(0, 0, 0),        // 0 background
            SkinColor(24, 33, 41),     // 1 grid
        ]
        // 2...17: bottom of the bar to the top, green climbing into yellow.
        for step in 0..<16 {
            let t = Double(step) / 15.0
            let red = UInt8(40 + t * 200)
            let green = UInt8(220 - t * 40)
            colors.append(SkinColor(red, green, 40))
        }
        colors.append(SkinColor(255, 255, 255))  // 18 peak
        colors.append(SkinColor(20, 220, 90))    // 19 oscilloscope
        colors.append(SkinColor(20, 200, 80))    // 20
        colors.append(SkinColor(20, 180, 70))    // 21
        colors.append(SkinColor(20, 160, 60))    // 22
        colors.append(SkinColor(0, 0, 0))        // 23 unused
        return colors
    }()

    public static let `default` = VisColors(colors: defaults)
}
