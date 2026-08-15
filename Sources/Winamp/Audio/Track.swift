import AVFoundation
import Foundation

/// One playable item.
struct Track: Identifiable, Equatable {
    let id = UUID()
    let url: URL

    var title: String
    var artist: String?
    var duration: TimeInterval
    var sampleRate: Int
    var channelCount: Int
    /// Kilobits per second, estimated from the file when the container does not
    /// state it.
    var bitrate: Int?

    var isStereo: Bool { channelCount >= 2 }

    /// What the marquee shows: "artist - title" when both are known, the
    /// filename otherwise.
    var displayName: String {
        if let artist, !artist.isEmpty, !title.isEmpty {
            return "\(artist) - \(title)"
        }
        return title
    }

    static func == (lhs: Track, rhs: Track) -> Bool { lhs.id == rhs.id }
}

enum MetadataReader {
    /// Reads what can be read synchronously: format, duration, and a title
    /// derived from the filename. Tags arrive later via `enrich`.
    static func read(_ url: URL) -> Track? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let format = file.processingFormat
        let sampleRate = Int(format.sampleRate)
        let duration = sampleRate > 0 ? Double(file.length) / format.sampleRate : 0

        var bitrate: Int?
        if duration > 0,
            let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
        {
            bitrate = Int((Double(size) * 8 / duration / 1000).rounded())
        }

        return Track(
            url: url,
            title: url.deletingPathExtension().lastPathComponent,
            artist: nil,
            duration: duration,
            sampleRate: sampleRate,
            channelCount: Int(format.channelCount),
            bitrate: bitrate
        )
    }

    /// Pulls title and artist out of the container's metadata. Asynchronous
    /// because `AVAsset` will not load metadata any other way on modern SDKs.
    static func enrich(_ track: Track) async -> Track {
        var track = track
        let asset = AVURLAsset(url: track.url)
        guard let items = try? await asset.load(.commonMetadata) else { return track }

        for item in items {
            guard let key = item.commonKey else { continue }
            let value = try? await item.load(.stringValue)
            guard let value, !value.isEmpty else { continue }
            switch key {
            case .commonKeyTitle: track.title = value
            case .commonKeyArtist: track.artist = value
            default: break
            }
        }

        // Prefer the container's own bitrate when it reports one.
        if let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first,
            let rate = try? await audioTrack.load(.estimatedDataRate), rate > 0
        {
            track.bitrate = Int((rate / 1000).rounded())
        }
        return track
    }
}
