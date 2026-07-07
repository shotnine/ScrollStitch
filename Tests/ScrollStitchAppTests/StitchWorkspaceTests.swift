import Darwin
import ScrollStitchCore
@testable import ScrollStitch
import UIKit
import XCTest

@MainActor
final class StitchWorkspaceTests: XCTestCase {
    func testStitchRunsProcessingOperationAwayFromMainThread() async throws {
        let probe = ThreadProbe()
        let workspace = StitchWorkspace { request in
            await probe.record(pthread_main_np() == 1)
            let image = TestImageFactory.solidImage()
            return StitchProcessingOutput(
                resultImage: image,
                stitchPlan: StitchPlan(sourceImages: [image], seams: []),
                sourceFrameCount: request.sourceImages.count,
                keptFrameCount: request.sourceImages.count
            )
        }

        workspace.mode = .screenshots
        workspace.selectedImages = [TestImageFactory.solidImage()]

        await workspace.stitch()

        let recordedValues = await probe.recordedValues()
        XCTAssertEqual(recordedValues, [false])
        XCTAssertNotNil(workspace.resultImage)
        XCTAssertEqual(workspace.sourceFrameCount, 1)
        XCTAssertEqual(workspace.keptFrameCount, 1)
    }
}

private actor ThreadProbe {
    private var values: [Bool] = []

    func record(_ isMainThread: Bool) {
        values.append(isMainThread)
    }

    func recordedValues() -> [Bool] {
        values
    }
}

private enum TestImageFactory {
    static func solidImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        return renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
    }
}
