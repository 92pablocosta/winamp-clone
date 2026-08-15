import Compression
import Foundation

/// A minimal ZIP reader, enough for `.wsz` skins and nothing more.
///
/// Written by hand rather than taken from a package: the format subset that
/// skins use is small, and the project carries no dependencies. Raw DEFLATE
/// comes from the system `Compression` framework.
///
/// Real skins are messy, so this reader is deliberately forgiving. A member
/// whose CRC does not match is still returned, with a warning — Winamp renders
/// those skins, and at least one archive in any random sample of a dozen has a
/// corrupt member. Rejecting it would be technically correct and practically
/// useless.
public final class ZipArchive {
    public struct Entry: Sendable {
        /// Path as stored in the archive.
        public let path: String
        /// Lowercased basename, which is how skins are addressed.
        public let name: String
        /// Nesting depth of `path`; shallower entries win when names collide.
        public let depth: Int

        let method: UInt16
        let storedCRC: UInt32
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    public enum Failure: Error, CustomStringConvertible {
        case notAZipArchive
        case truncated
        case zip64Unsupported
        case encrypted(String)
        case unsupportedCompression(String, UInt16)
        case inflateFailed(String)
        case memberNotFound(String)

        public var description: String {
            switch self {
            case .notAZipArchive: return "not a zip archive"
            case .truncated: return "archive is truncated"
            case .zip64Unsupported: return "zip64 archives are not supported"
            case .encrypted(let name): return "\(name) is encrypted"
            case .unsupportedCompression(let name, let method):
                return "\(name) uses compression method \(method)"
            case .inflateFailed(let name): return "\(name) failed to decompress"
            case .memberNotFound(let name): return "\(name) is not in the archive"
            }
        }
    }

    private let data: Data
    public let entries: [Entry]

    /// Non-fatal problems found while reading. Worth surfacing, never worth
    /// failing over.
    public private(set) var warnings: [String] = []

    /// Lowercased basename to entry. Shallowest path wins, so a skin that
    /// contains both `main.bmp` and `extras/main.bmp` resolves to the former.
    private let index: [String: Entry]

    public convenience init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .mappedIfSafe))
    }

    public init(data: Data) throws {
        self.data = data
        self.entries = try Self.readCentralDirectory(data)

        var index: [String: Entry] = [:]
        for entry in entries {
            // Finder and some packagers leave resource-fork twins behind. They
            // are not skin files and must never shadow the real ones.
            if entry.path.hasPrefix("__MACOSX/") || entry.name.hasPrefix("._") { continue }
            if entry.name.isEmpty { continue }
            if let existing = index[entry.name], existing.depth <= entry.depth { continue }
            index[entry.name] = entry
        }
        self.index = index
    }

    // MARK: - Lookup

    /// Case-insensitive lookup by basename. Skins in the wild mix `MAIN.BMP`,
    /// `Main.bmp`, and `main.bmp`, sometimes within one archive.
    public func contains(_ name: String) -> Bool {
        index[name.lowercased()] != nil
    }

    public func names() -> [String] {
        index.keys.sorted()
    }

    public func read(_ name: String) throws -> Data {
        guard let entry = index[name.lowercased()] else {
            throw Failure.memberNotFound(name)
        }
        return try read(entry)
    }

    public func read(_ entry: Entry) throws -> Data {
        let payload = try locatePayload(of: entry)

        let inflated: Data
        switch entry.method {
        case 0:
            inflated = payload
        case 8:
            guard let result = Self.inflate(payload, expecting: entry.uncompressedSize) else {
                throw Failure.inflateFailed(entry.path)
            }
            inflated = result
        default:
            throw Failure.unsupportedCompression(entry.path, entry.method)
        }

        if entry.storedCRC != 0, Self.crc32(inflated) != entry.storedCRC {
            warnings.append("\(entry.path): CRC mismatch, using the data anyway")
        }
        return inflated
    }

    /// Reads every member whose basename passes `filter`. Members that fail are
    /// skipped with a warning rather than aborting the whole skin.
    public func readAll(where filter: (String) -> Bool = { _ in true }) -> [String: Data] {
        var result: [String: Data] = [:]
        for (name, entry) in index where filter(name) {
            do {
                result[name] = try read(entry)
            } catch {
                warnings.append("\(entry.path): \(error)")
            }
        }
        return result
    }

    // MARK: - Central directory

    private static func readCentralDirectory(_ data: Data) throws -> [Entry] {
        guard data.count >= 22 else { throw Failure.truncated }

        // The end-of-central-directory record sits at the tail, behind a
        // comment of up to 65535 bytes.
        let searchWindow = min(data.count, 22 + 65535)
        var eocd: Int?
        var cursor = data.count - 22
        let limit = data.count - searchWindow
        while cursor >= limit {
            if data.u32(cursor) == 0x0605_4B50 { eocd = cursor; break }
            cursor -= 1
        }
        guard let eocd else { throw Failure.notAZipArchive }

        let entryCount = Int(data.u16(eocd + 10))
        let directoryOffset = Int(data.u32(eocd + 16))

        if entryCount == 0xFFFF || directoryOffset == 0xFFFF_FFFF {
            throw Failure.zip64Unsupported
        }
        guard directoryOffset < data.count else { throw Failure.truncated }

        var entries: [Entry] = []
        entries.reserveCapacity(entryCount)

        var position = directoryOffset
        for _ in 0..<entryCount {
            guard position + 46 <= data.count, data.u32(position) == 0x0201_4B50 else { break }

            let flags = data.u16(position + 8)
            let method = data.u16(position + 10)
            let crc = data.u32(position + 16)
            let compressed = Int(data.u32(position + 20))
            let uncompressed = Int(data.u32(position + 24))
            let nameLength = Int(data.u16(position + 28))
            let extraLength = Int(data.u16(position + 30))
            let commentLength = Int(data.u16(position + 32))
            let localOffset = Int(data.u32(position + 42))

            let nameStart = position + 46
            guard nameStart + nameLength <= data.count else { break }
            let rawName = data.subdata(in: nameStart..<(nameStart + nameLength))
            let path = String(decoding: rawName, as: UTF8.self)

            // Bit 0 of the general purpose flags means the member is encrypted.
            let encrypted = (flags & 1) != 0
            let isDirectory = path.hasSuffix("/")

            if !isDirectory && !encrypted {
                let base = (path as NSString).lastPathComponent.lowercased()
                entries.append(
                    Entry(
                        path: path,
                        name: base,
                        depth: path.reduce(into: 0) { count, ch in if ch == "/" { count += 1 } },
                        method: method,
                        storedCRC: crc,
                        compressedSize: compressed,
                        uncompressedSize: uncompressed,
                        localHeaderOffset: localOffset
                    )
                )
            }

            position = nameStart + nameLength + extraLength + commentLength
        }

        return entries
    }

    /// The local header repeats the name and extra fields, and its extra field
    /// length often differs from the central directory's, so the payload offset
    /// has to be computed from the local header itself.
    private func locatePayload(of entry: Entry) throws -> Data {
        let header = entry.localHeaderOffset
        guard header + 30 <= data.count, data.u32(header) == 0x0403_4B50 else {
            throw Failure.truncated
        }
        let nameLength = Int(data.u16(header + 26))
        let extraLength = Int(data.u16(header + 28))
        let start = header + 30 + nameLength + extraLength
        let end = start + entry.compressedSize
        guard end <= data.count, start <= end else { throw Failure.truncated }
        return data.subdata(in: start..<end)
    }

    // MARK: - Inflate

    /// `COMPRESSION_ZLIB` in Apple's framework means raw DEFLATE, which is
    /// exactly what ZIP stores.
    private static func inflate(_ input: Data, expecting size: Int) -> Data? {
        if size == 0 { return Data() }
        guard !input.isEmpty else { return nil }

        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { destination -> Int in
            input.withUnsafeBytes { source -> Int in
                guard
                    let destinationBase = destination.bindMemory(to: UInt8.self).baseAddress,
                    let sourceBase = source.bindMemory(to: UInt8.self).baseAddress
                else { return 0 }
                return compression_decode_buffer(
                    destinationBase, size,
                    sourceBase, input.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        guard written == size else { return nil }
        return output
    }

    // MARK: - CRC32

    private static let crcTable: [UInt32] = {
        (0..<256).map { index -> UInt32 in
            var value = UInt32(index)
            for _ in 0..<8 {
                value = (value & 1) != 0 ? (0xEDB8_8320 ^ (value >> 1)) : (value >> 1)
            }
            return value
        }
    }()

    /// Exposed so the verification tool can check the implementation against a
    /// known-answer vector.
    public static func checksum(_ data: Data) -> UInt32 { crc32(data) }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        data.withUnsafeBytes { raw in
            for byte in raw.bindMemory(to: UInt8.self) {
                crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
            }
        }
        return crc ^ 0xFFFF_FFFF
    }
}

// MARK: - Little-endian reads

extension Data {
    fileprivate func u16(_ offset: Int) -> UInt16 {
        guard offset + 2 <= count else { return 0 }
        let base = startIndex + offset
        return UInt16(self[base]) | (UInt16(self[base + 1]) << 8)
    }

    fileprivate func u32(_ offset: Int) -> UInt32 {
        guard offset + 4 <= count else { return 0 }
        let base = startIndex + offset
        return UInt32(self[base])
            | (UInt32(self[base + 1]) << 8)
            | (UInt32(self[base + 2]) << 16)
            | (UInt32(self[base + 3]) << 24)
    }
}
