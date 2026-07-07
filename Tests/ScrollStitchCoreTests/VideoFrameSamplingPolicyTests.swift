import XCTest
@testable import ScrollStitchCore

final class VideoFrameSamplingPolicyTests: XCTestCase {
    func testDistributesSamplesWhenIntervalWouldExceedMaximumFrameCount() {
        let policy = VideoFrameSamplingPolicy(interval: 0.5, maximumFrameCount: 5)

        XCTAssertEqual(policy.sampleTimes(duration: 3.2), [0, 0.8, 1.6, 2.4, 3.2])
    }

    func testLongDurationsAreSampledAcrossWholeRecordingAndIncludeFinalFrame() {
        let policy = VideoFrameSamplingPolicy(interval: 0.5, maximumFrameCount: 5)

        XCTAssertEqual(policy.sampleTimes(duration: 10), [0, 2.5, 5, 7.5, 10])
    }

    func testIncludesFinalFrameWhenRegularSamplingHasCapacity() {
        let policy = VideoFrameSamplingPolicy(interval: 0.5, maximumFrameCount: 5)

        XCTAssertEqual(policy.sampleTimes(duration: 1.2), [0, 0.5, 1.0, 1.2])
    }

    func testIncludesFirstAndFinalFrameForShortVideos() {
        let policy = VideoFrameSamplingPolicy(interval: 1.0, maximumFrameCount: 8)

        XCTAssertEqual(policy.sampleTimes(duration: 0.2), [0, 0.2])
    }
}
