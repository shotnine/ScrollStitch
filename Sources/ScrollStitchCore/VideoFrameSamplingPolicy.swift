import Foundation

public struct VideoFrameSamplingPolicy {
    public var interval: TimeInterval
    public var maximumFrameCount: Int

    public init(interval: TimeInterval = 0.45, maximumFrameCount: Int = 60) {
        self.interval = max(0.1, interval)
        self.maximumFrameCount = max(1, maximumFrameCount)
    }

    public func sampleTimes(duration: TimeInterval) -> [TimeInterval] {
        guard duration > 0 else {
            return [0]
        }

        let finalTime = roundToMilliseconds(duration)
        var regularTimes = stride(from: 0, through: duration, by: interval)
            .map(roundToMilliseconds)

        if regularTimes.last != finalTime {
            regularTimes.append(finalTime)
        }

        guard regularTimes.count > maximumFrameCount else {
            return regularTimes
        }

        guard maximumFrameCount > 1 else {
            return [0]
        }

        let distributedInterval = duration / TimeInterval(maximumFrameCount - 1)
        var times = (0..<maximumFrameCount).map { index in
            roundToMilliseconds(TimeInterval(index) * distributedInterval)
        }
        times[times.count - 1] = finalTime

        return times
    }

    private func roundToMilliseconds(_ time: TimeInterval) -> TimeInterval {
        round(time * 1000) / 1000
    }
}
