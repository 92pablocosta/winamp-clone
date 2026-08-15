import Foundation

/// The list of tracks and the order they play in.
@MainActor
final class Playlist {
    private(set) var tracks: [Track] = []
    private(set) var currentIndex: Int?

    var repeats = false
    var shuffle = false {
        didSet { if shuffle != oldValue { rebuildShuffleOrder() } }
    }

    /// Shuffle in Winamp is an order, not a dice roll: every track plays once
    /// before any repeats.
    private var shuffleOrder: [Int] = []
    private var shufflePosition = 0

    var current: Track? {
        guard let currentIndex, tracks.indices.contains(currentIndex) else { return nil }
        return tracks[currentIndex]
    }

    var isEmpty: Bool { tracks.isEmpty }
    var totalDuration: TimeInterval { tracks.reduce(0) { $0 + $1.duration } }

    // MARK: - Editing

    func append(_ track: Track) {
        tracks.append(track)
        rebuildShuffleOrder()
    }

    func append(contentsOf newTracks: [Track]) {
        guard !newTracks.isEmpty else { return }
        tracks.append(contentsOf: newTracks)
        rebuildShuffleOrder()
    }

    func replace(with newTracks: [Track]) {
        tracks = newTracks
        currentIndex = newTracks.isEmpty ? nil : 0
        rebuildShuffleOrder()
    }

    func remove(atOffsets offsets: IndexSet) {
        // Written out rather than using `remove(atOffsets:)`, which comes from
        // SwiftUI and cannot be linked into an AppKit-only binary.
        let playing = current
        tracks = tracks.enumerated()
            .filter { !offsets.contains($0.offset) }
            .map(\.element)
        currentIndex = playing.flatMap { track in tracks.firstIndex(where: { $0.id == track.id }) }
        rebuildShuffleOrder()
    }

    func removeAll() {
        tracks.removeAll()
        currentIndex = nil
        shuffleOrder = []
        shufflePosition = 0
    }

    func update(_ track: Track) {
        guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { return }
        tracks[index] = track
    }

    // MARK: - Navigation

    @discardableResult
    func select(_ index: Int) -> Track? {
        guard tracks.indices.contains(index) else { return nil }
        currentIndex = index
        if shuffle, let position = shuffleOrder.firstIndex(of: index) {
            shufflePosition = position
        }
        return tracks[index]
    }

    /// The next track, or nil at the end of the list when not repeating.
    @discardableResult
    func advance() -> Track? {
        guard !tracks.isEmpty else { return nil }

        if shuffle {
            shufflePosition += 1
            if shufflePosition >= shuffleOrder.count {
                guard repeats else { return nil }
                rebuildShuffleOrder()
                shufflePosition = 0
            }
            currentIndex = shuffleOrder[shufflePosition]
            return current
        }

        let next = (currentIndex ?? -1) + 1
        if next >= tracks.count {
            guard repeats else { return nil }
            currentIndex = 0
            return current
        }
        currentIndex = next
        return current
    }

    @discardableResult
    func retreat() -> Track? {
        guard !tracks.isEmpty else { return nil }

        if shuffle {
            shufflePosition = max(0, shufflePosition - 1)
            currentIndex = shuffleOrder.isEmpty ? nil : shuffleOrder[shufflePosition]
            return current
        }

        let previous = (currentIndex ?? 0) - 1
        if previous < 0 {
            guard repeats else { return current }
            currentIndex = tracks.count - 1
            return current
        }
        currentIndex = previous
        return current
    }

    private func rebuildShuffleOrder() {
        guard shuffle else {
            shuffleOrder = []
            shufflePosition = 0
            return
        }
        shuffleOrder = Array(tracks.indices).shuffled()
        // Keep playing whatever is playing rather than jumping on reshuffle.
        if let currentIndex, let position = shuffleOrder.firstIndex(of: currentIndex) {
            shufflePosition = position
        } else {
            shufflePosition = 0
        }
    }
}
