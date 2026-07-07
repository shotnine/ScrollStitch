import AVFoundation
import ScrollStitchCore
import UIKit

struct VideoFrameExtractionResult {
    let sourceFrameCount: Int
    let keptFrames: [UIImage]
}

struct VideoFrameExtractor {
    func extractFrames(from url: URL, policy: VideoFrameSamplingPolicy) async throws -> [UIImage] {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let times = policy.sampleTimes(duration: duration)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.08, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.08, preferredTimescale: 600)

        return try times.map { time in
            let cmTime = CMTime(seconds: time, preferredTimescale: 600)
            let cgImage = try generator.copyCGImage(at: cmTime, actualTime: nil)
            return UIImage(cgImage: cgImage)
        }
    }

    func extractDeduplicatedFrames(
        from url: URL,
        policy: VideoFrameSamplingPolicy,
        deduplicator: FrameDeduplicator
    ) async throws -> VideoFrameExtractionResult {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let times = policy.sampleTimes(duration: duration)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.08, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.08, preferredTimescale: 600)

        var keptFrames: [UIImage] = []
        for (index, time) in times.enumerated() {
            let image = try autoreleasepool { () throws -> UIImage in
                let cmTime = CMTime(seconds: time, preferredTimescale: 600)
                let cgImage = try generator.copyCGImage(at: cmTime, actualTime: nil)
                return UIImage(cgImage: cgImage)
            }

            guard let previous = keptFrames.last else {
                keptFrames.append(image)
                continue
            }

            if index == times.count - 1 {
                keptFrames.append(image)
            } else if try deduplicator.shouldKeep(image, after: previous) {
                keptFrames.append(image)
            }
        }

        return VideoFrameExtractionResult(sourceFrameCount: times.count, keptFrames: keptFrames)
    }
}
