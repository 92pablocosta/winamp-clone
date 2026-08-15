import AppKit
import Foundation
import MediaPlayer

/// System integration for playback: the Now Playing panel in Control Centre,
/// and the keyboard's media keys.
///
/// Both come from the same place. Registering as a Now Playing app is what
/// earns the media keys, so there is no need for an event tap or an
/// accessibility grant.
@MainActor
final class NowPlaying {
    private let player: Player
    private var commandsRegistered = false

    init(player: Player) {
        self.player = player
        registerCommands()
    }

    private var center: MPNowPlayingInfoCenter { .default() }
    private var commands: MPRemoteCommandCenter { .shared() }

    private func registerCommands() {
        guard !commandsRegistered else { return }
        commandsRegistered = true

        commands.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.player.play()
            return .success
        }
        commands.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.player.state.status == .playing { self.player.pause() }
            return .success
        }
        commands.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.player.pause()  // Pause toggles: it resumes when already paused.
            return .success
        }
        commands.nextTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.player.next()
            return .success
        }
        commands.previousTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.player.previous()
            return .success
        }
        commands.stopCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            self.player.stop()
            return .success
        }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard
                let self,
                let event = event as? MPChangePlaybackPositionCommandEvent,
                self.player.engine.duration > 0
            else { return .commandFailed }
            self.player.seek(toFraction: event.positionTime / self.player.engine.duration)
            return .success
        }
    }

    /// Pushes the current track to Control Centre. Called when the track or the
    /// transport state changes, not on every clock tick — the system
    /// extrapolates elapsed time from the playback rate.
    func update(with state: PlayerDisplayState) {
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = state.title
        if let track = player.playlist.current {
            if let artist = track.artist { info[MPMediaItemPropertyArtist] = artist }
        }
        info[MPMediaItemPropertyPlaybackDuration] = state.duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = state.elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = state.status == .playing ? 1.0 : 0.0
        info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.audio.rawValue

        center.nowPlayingInfo = info
        center.playbackState = {
            switch state.status {
            case .playing: return .playing
            case .paused: return .paused
            case .stopped: return .stopped
            }
        }()
    }
}
