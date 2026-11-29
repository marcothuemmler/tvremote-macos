import Foundation
import ItsytvCore

struct TVPlaybackControls {
    let player: MRPManager

    enum Jump: Equatable {
        case backward, forward

        var command: MediaCommand {
            self == .backward ? .skipBackward : .skipForward
        }

        var offset: TimeInterval {
            self == .backward ? -10 : 10
        }
    }

    var currentItem: NowPlayingState? {
        guard player.isConnected, let item = player.nowPlaying,
              let title = item.title, !title.isEmpty else { return nil }
        if !item.isPlaying, let duration = timelineDuration(for: item),
           let elapsed = item.elapsedTime, elapsed >= duration {
            return nil
        }
        return item
    }

    func timelineDuration(for item: NowPlayingState) -> TimeInterval? {
        timeline(for: item)?.duration
    }

    func position(for item: NowPlayingState, at date: Date) -> TimeInterval? {
        timeline(for: item)?.position(at: date)
    }

    private func timeline(for item: NowPlayingState) -> TVPlaybackTimeline? {
        TVPlaybackTimeline(
            duration: item.duration,
            elapsed: item.elapsedTime,
            rate: Double(item.playbackRate),
            reportedAt: item.timestamp
        )
    }

    func canSeek(in item: NowPlayingState) -> Bool {
        player.isConnected && timelineDuration(for: item) != nil
            && player.supportedCommands.contains(.seekToPlaybackPosition)
    }

    func canJump(_ jump: Jump) -> Bool {
        guard player.isConnected, let item = currentItem else { return false }
        return player.supportedCommands.contains(jump.command) || canSeek(in: item)
    }

    func jump(_ jump: Jump) {
        guard player.isConnected, let item = currentItem else { return }
        if player.supportedCommands.contains(jump.command) {
            player.sendSkip(jump.command, interval: 10)
        } else {
            guard let position = position(for: item, at: .now) else { return }
            seek(to: position + jump.offset, in: item)
        }
    }

    func seek(to position: TimeInterval, in item: NowPlayingState) {
        guard position.isFinite, canSeek(in: item),
              let current = currentItem, TVPlaybackItemKey(current) == TVPlaybackItemKey(item),
              let duration = timelineDuration(for: current) else { return }
        player.seekToPosition(min(max(position, 0), duration))
    }
}

struct TVPlaybackItemKey: Equatable, Hashable {
    let title: String?
    let artist: String?
    let album: String?

    init(_ item: NowPlayingState) {
        title = item.title
        artist = item.artist
        album = item.album
    }
}
