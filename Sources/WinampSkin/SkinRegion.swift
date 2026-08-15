import Foundation

/// Non-rectangular window shapes from `region.txt`.
///
/// Most skins ship no region file at all, in which case every window is a plain
/// rectangle. When one is present it gives, per window state, a list of polygons
/// whose union is the visible area.
///
/// The format is two keys per section. `NumPoints` is a comma-separated list of
/// vertex counts, one entry per polygon. `PointList` is a single flat run of
/// `x,y` pairs that has to be split up according to those counts.
public struct SkinRegion: Sendable, Equatable {
    public struct Polygon: Sendable, Equatable {
        public let points: [CGPoint]
        public init(points: [CGPoint]) { self.points = points }
    }

    public enum Window: String, CaseIterable, Sendable {
        case normal = "normal"
        case windowShade = "windowshade"
        case equalizer = "equalizer"
        case equalizerWindowShade = "equalizerws"
    }

    public let polygons: [Window: [Polygon]]

    public init(polygons: [Window: [Polygon]]) {
        self.polygons = polygons
    }

    public static let empty = SkinRegion(polygons: [:])

    public var isEmpty: Bool { polygons.isEmpty }

    public func polygons(for window: Window) -> [Polygon] {
        polygons[window] ?? []
    }

    public init(parsing text: String) {
        let ini = INIFile(text)
        var result: [Window: [Polygon]] = [:]

        for window in Window.allCases {
            guard
                let countsRaw = ini.value("NumPoints", in: window.rawValue),
                let pointsRaw = ini.value("PointList", in: window.rawValue)
            else { continue }

            let counts = countsRaw
                .split(whereSeparator: { $0 == "," || $0 == " " })
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { $0 > 0 }

            let numbers = pointsRaw
                .split(whereSeparator: { $0 == "," || $0 == " " })
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }

            guard !counts.isEmpty, numbers.count >= 2 else { continue }

            var polygons: [Polygon] = []
            var cursor = 0
            for count in counts {
                let needed = count * 2
                guard cursor + needed <= numbers.count else { break }
                var points: [CGPoint] = []
                points.reserveCapacity(count)
                for step in 0..<count {
                    let x = numbers[cursor + step * 2]
                    let y = numbers[cursor + step * 2 + 1]
                    points.append(CGPoint(x: x, y: y))
                }
                cursor += needed
                if points.count >= 3 { polygons.append(Polygon(points: points)) }
            }

            if !polygons.isEmpty { result[window] = polygons }
        }

        self.polygons = result
    }
}
