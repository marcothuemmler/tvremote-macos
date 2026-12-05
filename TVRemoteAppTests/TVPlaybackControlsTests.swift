import Foundation
import ItsytvCore
import Testing
@testable import TVRemoteApp

@MainActor
struct TVPlaybackControlsTests {
    @Test(arguments: [false, true])
    func showsNativeJumpForStreamsWithoutPlaybackTiming(hasMetadata: Bool) {
        let item = hasMetadata
            ? NowPlayingState(title: "Live stream", playbackRate: 0, timestamp: .distantPast)
            : nil
        let visibility = TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: item, commands: [.skipBackward]
        )
        #expect(visibility.showsButtons)
        #expect(visibility.reportedIsPlaying == nil)
    }

    @Test func showsJumpWhenOnlyPauseIsAdvertisedAndSeekingIsAvailable() {
        let stream = NowPlayingState(
            duration: 100, elapsedTime: 50, playbackRate: 0, timestamp: .distantPast
        )
        #expect(TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: stream, commands: [.pause, .seekToPlaybackPosition]
        ).showsButtons)
    }

    @Test func hidesJumpForPausedAndFinishedMedia() {
        let paused = NowPlayingState(
            duration: 100, elapsedTime: 50, playbackRate: 0, timestamp: .distantPast
        )
        var finished = paused
        finished.elapsedTime = 100
        let pausedStream = NowPlayingState(playbackRate: 0, timestamp: .distantPast)

        #expect(!TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: paused, commands: [.skipBackward, .pause, .play]
        ).showsButtons)
        #expect(!TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: finished, commands: [.skipBackward, .pause]
        ).showsButtons)
        #expect(!TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: pausedStream, commands: [.skipBackward, .play]
        ).showsButtons)
    }

    @Test func hidesJumpWhenIdleOrDisconnected() {
        #expect(!TVPlaybackControls.jumpButtonVisibility(
            isConnected: true, item: nil, commands: []
        ).showsButtons)
        #expect(!TVPlaybackControls.jumpButtonVisibility(
            isConnected: false, item: nil, commands: [.skipBackward]
        ).showsButtons)
    }

    @Test func prefersExactSeekWhenPlayerAlsoAdvertisesSkip() {
        let date = Date()
        let item = NowPlayingState(duration: 100, elapsedTime: 50, playbackRate: 1, timestamp: date)
        let commands: Set<MediaCommand> = [.skipForward, .seekToPlaybackPosition]
        #expect(TVPlaybackControls.jumpAction(
            for: .forward, isConnected: true, item: item, commands: commands, at: date
        ) == .seek(60))

        var nearStart = item
        nearStart.elapsedTime = 3
        #expect(TVPlaybackControls.jumpAction(
            for: .backward, isConnected: true, item: nearStart, commands: commands, at: date
        ) == .seek(0))
    }

    @Test func usesClickpadDuringPlayingStreamWithoutTimeline() {
        let date = Date()
        let item = NowPlayingState(playbackRate: 1, timestamp: date)
        #expect(TVPlaybackControls.jumpAction(
            for: .backward, isConnected: true, item: item, commands: [.skipBackward], at: date
        ) == .clickpad(.left))
        #expect(TVPlaybackControls.jumpAction(
            for: .forward, isConnected: true, item: item, commands: [], at: date
        ) == .clickpad(.right))
    }

    @Test func usesAdvertisedSkipWhenPlaybackHasNoItem() {
        let date = Date()
        #expect(TVPlaybackControls.jumpAction(
            for: .backward, isConnected: true, item: nil, commands: [.skipBackward], at: date
        ) == .skip(.skipBackward))
        #expect(TVPlaybackControls.jumpAction(
            for: .forward, isConnected: true, item: nil, commands: [.skipBackward], at: date
        ) == nil)
    }
}
