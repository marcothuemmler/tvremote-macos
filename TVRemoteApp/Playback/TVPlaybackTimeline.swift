import Foundation

struct TVPlaybackTimeline {
    let duration: TimeInterval
    private let elapsed: TimeInterval
    private let rate: Double
    private let reportedAt: Date

    init?(duration: TimeInterval?, elapsed: TimeInterval?, rate: Double, reportedAt: Date) {
        guard let duration, duration.isFinite, duration > 0,
              let elapsed, elapsed.isFinite, elapsed >= 0 else { return nil }

        self.duration = duration
        self.elapsed = elapsed
        self.rate = rate
        self.reportedAt = reportedAt
    }

    func position(at date: Date) -> TimeInterval {
        let age = max(0, date.timeIntervalSince(reportedAt))
        let estimate = rate.isFinite ? elapsed + age * rate : elapsed
        return min(max(estimate.isFinite ? estimate : elapsed, 0), duration)
    }
}
