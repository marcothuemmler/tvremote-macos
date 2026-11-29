import Foundation
import Testing
@testable import TVRemoteApp

@MainActor
struct TVPlaybackTimelineTests {
    private let reportedAt = Date(timeIntervalSince1970: 1_000)

    @Test(arguments: [nil, 0, -1, .infinity, .nan] as [TimeInterval?])
    func rejectsInvalidDuration(_ duration: TimeInterval?) {
        #expect(TVPlaybackTimeline(duration: duration, elapsed: 0, rate: 1, reportedAt: reportedAt) == nil)
    }

    @Test(arguments: [nil, -1, -.infinity, .nan] as [TimeInterval?])
    func rejectsInvalidReportedPosition(_ elapsed: TimeInterval?) {
        #expect(TVPlaybackTimeline(duration: 100, elapsed: elapsed, rate: 1, reportedAt: reportedAt) == nil)
    }

    @Test func extrapolatesFromTheReportedPositionAndRate() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 20, rate: 1.5, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(4)) == 26)
    }

    @Test func leavesPausedPlaybackAtTheReportedPosition() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 20, rate: 0, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(40)) == 20)
    }

    @Test func clampsToTheEndOfTheItem() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 95, rate: 1, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(10)) == 100)
    }

    @Test func clampsReversePlaybackToZero() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 5, rate: -1, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(10)) == 0)
    }

    @Test func doesNotExtrapolateBeforeTheReportTimestamp() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 20, rate: 1, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(-10)) == 20)
    }

    @Test func fallsBackToTheReportedPositionWhenTheRateIsInvalid() throws {
        let timeline = try #require(TVPlaybackTimeline(duration: 100, elapsed: 20, rate: .nan, reportedAt: reportedAt))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(10)) == 20)
    }

    @Test func fallsBackToTheReportedPositionWhenTheEstimateOverflows() throws {
        let timeline = try #require(TVPlaybackTimeline(
            duration: 100, elapsed: 20, rate: .greatestFiniteMagnitude, reportedAt: reportedAt
        ))
        #expect(timeline.position(at: reportedAt.addingTimeInterval(10)) == 20)
    }
}
