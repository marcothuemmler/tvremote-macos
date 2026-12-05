import Foundation
import ItsytvCore

struct TVPlaybackControls {
    let remote: AppleTVManager

    var player: MRPManager { remote.mrpManager }

    enum Jump: Equatable {
        case backward, forward

        var command: MediaCommand {
            self == .backward ? .skipBackward : .skipForward
        }

        var offset: TimeInterval {
            self == .backward ? -10 : 10
        }

        var clickpadButton: CompanionButton {
            self == .backward ? .left : .right
        }
    }

    enum JumpAction: Equatable {
        case seek(TimeInterval)
        case skip(MediaCommand)
        case clickpad(CompanionButton)
    }

    enum JumpButtonVisibility {
        case playing, paused, streamWithJumpCommands, inactive

        var showsButtons: Bool { self == .playing || self == .streamWithJumpCommands }

        var reportedIsPlaying: Bool? {
            switch self {
            case .playing: true
            case .paused: false
            case .streamWithJumpCommands, .inactive: nil
            }
        }
    }

    var jumpButtonVisibility: JumpButtonVisibility {
        Self.jumpButtonVisibility(
            isConnected: player.isConnected,
            item: player.nowPlaying,
            commands: player.supportedCommands
        )
    }

    static func jumpButtonVisibility(
        isConnected: Bool,
        item: NowPlayingState?,
        commands: Set<MediaCommand>
    ) -> JumpButtonVisibility {
        guard isConnected else { return .inactive }
        if item?.isPlaying == true { return .playing }
        if let item, hasEnded(item) { return .inactive }

        let canPlay = commands.contains(.play)
        let canPause = commands.contains(.pause)
        let canSkip = commands.contains(.skipBackward) || commands.contains(.skipForward)
        let hasTimeline = item.flatMap { timeline(for: $0) } != nil
        let canSeek = hasTimeline && commands.contains(.seekToPlaybackPosition)
        // A live player can publish native skip commands without a usable playback timeline.
        if canSkip || canSeek, !canPlay || canPause, !hasTimeline || (!canPlay && canPause) {
            return .streamWithJumpCommands
        }
        return item == nil ? .inactive : .paused
    }

    private var playbackItem: NowPlayingState? {
        guard player.isConnected, let item = player.nowPlaying, !Self.hasEnded(item) else { return nil }
        return item
    }

    var reportedIsPlaying: Bool? { jumpButtonVisibility.reportedIsPlaying }

    var currentItem: NowPlayingState? {
        guard let item = playbackItem, let title = item.title, !title.isEmpty else { return nil }
        return item
    }

    func timelineDuration(for item: NowPlayingState) -> TimeInterval? {
        Self.timeline(for: item)?.duration
    }

    func position(for item: NowPlayingState, at date: Date) -> TimeInterval? {
        Self.timeline(for: item)?.position(at: date)
    }

    private static func hasEnded(_ item: NowPlayingState) -> Bool {
        guard !item.isPlaying, let duration = timeline(for: item)?.duration,
              let elapsed = item.elapsedTime else { return false }
        return elapsed >= duration
    }

    private static func timeline(for item: NowPlayingState) -> TVPlaybackTimeline? {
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
        jumpAction(for: jump) != nil
    }

    func jump(_ jump: Jump) {
        guard let action = jumpAction(for: jump) else { return }
        switch action {
        case .seek(let position):
            player.seekToPosition(position)
        case .skip(let command):
            player.sendSkip(command, interval: Float(abs(jump.offset)))
        case .clickpad(let button):
            remote.pressButton(button)
        }
    }

    private func jumpAction(for jump: Jump) -> JumpAction? {
        guard remote.connectionStatus == .connected else { return nil }
        return Self.jumpAction(
            for: jump,
            isConnected: player.isConnected,
            item: player.nowPlaying,
            commands: player.supportedCommands,
            at: .now
        )
    }

    static func jumpAction(
        for jump: Jump,
        isConnected: Bool,
        item: NowPlayingState?,
        commands: Set<MediaCommand>,
        at date: Date
    ) -> JumpAction? {
        let visibility = jumpButtonVisibility(isConnected: isConnected, item: item, commands: commands)
        guard visibility.showsButtons else { return nil }

        let timeline = item.flatMap { Self.timeline(for: $0) }
        if commands.contains(.seekToPlaybackPosition), let timeline {
            let target = timeline.position(at: date) + jump.offset
            return .seek(min(max(target, 0), timeline.duration))
        }

        // Without timing, a clickpad press can skip within confirmed video playback.
        if visibility == .playing, timeline == nil {
            return .clickpad(jump.clickpadButton)
        }

        if commands.contains(jump.command) {
            return .skip(jump.command)
        }
        return visibility == .playing ? .clickpad(jump.clickpadButton) : nil
    }

    func seek(to position: TimeInterval, in item: NowPlayingState) {
        guard position.isFinite, canSeek(in: item),
              let current = playbackItem, TVPlaybackItemKey(current) == TVPlaybackItemKey(item),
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
