import Foundation
import ScrollStitchCore
import UIKit

typealias StitchProcessingOperation = @Sendable (StitchProcessingRequest) async throws -> StitchProcessingOutput

struct StitchProcessingRequest: @unchecked Sendable {
    enum Source: @unchecked Sendable {
        case screenshots([UIImage])
        case recording(URL)
    }

    let source: Source
    let minimumOverlap: Double
    let maximumOverlap: Double
    let mismatchThreshold: Double
    let frameInterval: Double
    let maximumFrameCount: Double
    let deduplicationThreshold: Double

    var sourceImages: [UIImage] {
        switch source {
        case .screenshots(let images): images
        case .recording: []
        }
    }
}

struct StitchProcessingOutput: @unchecked Sendable {
    let resultImage: UIImage
    let stitchPlan: StitchPlan
    let sourceFrameCount: Int
    let keptFrameCount: Int
}

struct StitchProcessingPipeline {
    static func process(_ request: StitchProcessingRequest) async throws -> StitchProcessingOutput {
        let sourceImages: [UIImage]
        let sourceFrameCount: Int
        let keptFrameCount: Int

        switch request.source {
        case .screenshots(let images):
            sourceImages = images
            sourceFrameCount = images.count
            keptFrameCount = images.count

        case .recording(let url):
            let policy = VideoFrameSamplingPolicy(
                interval: request.frameInterval,
                maximumFrameCount: Int(request.maximumFrameCount)
            )
            let deduplicator = FrameDeduplicator(threshold: request.deduplicationThreshold)
            let extraction = try await VideoFrameExtractor().extractDeduplicatedFrames(
                from: url,
                policy: policy,
                deduplicator: deduplicator
            )
            sourceImages = extraction.keptFrames
            sourceFrameCount = extraction.sourceFrameCount
            keptFrameCount = extraction.keptFrames.count
        }

        let stitcher = VerticalStitcher(
            minimumOverlap: Int(request.minimumOverlap),
            maximumOverlap: Int(request.maximumOverlap),
            mismatchThreshold: request.mismatchThreshold,
            sampleStride: 3
        )
        let result = try stitcher.stitchWithPlan(sourceImages)

        return StitchProcessingOutput(
            resultImage: result.image,
            stitchPlan: result.plan,
            sourceFrameCount: sourceFrameCount,
            keptFrameCount: keptFrameCount
        )
    }
}
