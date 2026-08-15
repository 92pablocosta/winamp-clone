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

    /// Replaces the order without interrupting playback: the playing track is
    /// located again by identity, wherever it has moved to.
    func reorder(_ newOrder: [Track], keepingCurrent playing: Track?) {
        tracks = newOrder
        currentIndex = playing.flatMap { track in tracks.firstIndex(where: { $0.id == track.id }) }
        rebuildShuffleOrder()
    }

    /// Moves a set of rows so they land at `destination`, keeping their
    /// relative order. The destination is expressed in the pre-move indexing,
    /// which is what a drop between two rows gives you.
    func move(_ indices: Set<Int>, to destination: Int) {
        let moving = indices.sorted().compactMap { tracks.indices.contains($0) ? tracks[$0] : nil }
        guard !moving.isEmpty else { return }

        let playing = current
        // How many of the moved rows were above the drop point: the insertion
        // index shifts down by that many once they are lifted out.
        let removedAbove = indices.filter { $0 < destination }.count
        var remaining = tracks.enumerated()
            .filter { !indices.contains($0.offset) }
            .map(\.element)

        let insertAt = max(0, min(remaining.count, destination - removedAbove))
        remaining.insert(contentsOf: moving, at: insertAt)
        tracks = remaining
        currentIndex = playing.flatMap { track in tracks.firstIndex(where: { $0.id == track.id }) }
        rebuildShuffleOrder()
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
            // Swap the chosen track into the current slot rather than moving
            // the cursor to it. Moving the cursor would silently mark
            // everything before it as already played, so picking a track that
            // happened to sit late in the order would cut the shuffle pass
            // short and strand the rest of the list.
            shuffleOrder.swapAt(position, shufflePosition)
        }
        return tracks[index]
    }

    /// What `advance` would return, without moving the cursor. Used to queue the
    /// next track for gapless playback while the current one is still playing.
    func peekNext() -> Track? {
        guard !tracks.isEmpty else { return nil }
        if shuffle {
            let next = shufflePosition + 1
            if next < shuffleOrder.count { return tracks[shuffleOrder[next]] }
            return repeats ? tracks[shuffleOrder.first ?? 0] : nil
        }
        let next = (currentIndex ?? -1) + 1
        if next < tracks.count { return tracks[next] }
        return repeats ? tracks.first : nil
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
        // A fresh order starts a fresh pass: the cursor goes to the front and
        // whatever is playing is swapped into that first slot. Pointing the
        // cursor at the current track instead would treat every track that
        // happened to shuffle ahead of it as already played, so a five-track
        // list could strand four of them.
        shufflePosition = 0
        if let currentIndex, let position = shuffleOrder.firstIndex(of: currentIndex) {
            shuffleOrder.swapAt(0, position)
        }
    }
}
