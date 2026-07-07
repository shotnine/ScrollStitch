import XCTest
import UIKit
@testable import ScrollStitchCore

final class StitchPlanTests: XCTestCase {
    func testStitcherReturnsSeamMetadata() throws {
        let top = TestImageFactory.stripedImage(
            width: 24,
            rows: [.red, .green, .blue, .yellow],
            rowHeight: 10
        )
        let bottom = TestImageFactory.stripedImage(
            width: 24,
            rows: [.blue, .yellow, .purple, .orange],
            rowHeight: 10
        )

        let result = try VerticalStitcher().stitchWithPlan([top, bottom])

        XCTAssertEqual(result.plan.seams.count, 1)
        XCTAssertEqual(result.plan.seams[0].pairIndex, 0)
        XCTAssertEqual(result.plan.seams[0].overlapHeight, 20)
        XCTAssertEqual(result.image.size.height, 60)
    }

    func testPlanRerendersWithCropBounds() throws {
        let top = TestImageFactory.stripedImage(
            width: 24,
            rows: [.red, .green, .blue, .yellow],
            rowHeight: 10
        )
        let bottom = TestImageFactory.stripedImage(
            width: 24,
            rows: [.blue, .yellow, .purple, .orange],
            rowHeight: 10
        )
        let result = try VerticalStitcher().stitchWithPlan([top, bottom])

        var plan = result.plan
        plan.topCrop = 10
        plan.bottomCrop = 10
        let cropped = try plan.render()

        XCTAssertEqual(cropped.size.width, 24)
        XCTAssertEqual(cropped.size.height, 40)
    }

    func testPlanRerendersWithManualSeamAdjustment() throws {
        let top = TestImageFactory.stripedImage(
            width: 24,
            rows: [.red, .green, .blue, .yellow],
            rowHeight: 10
        )
        let bottom = TestImageFactory.stripedImage(
            width: 24,
            rows: [.blue, .yellow, .purple, .orange],
            rowHeight: 10
        )
        let result = try VerticalStitcher().stitchWithPlan([top, bottom])

        var plan = result.plan
        plan.seams[0].manualAdjustment = 5
        let adjusted = try plan.render()

        XCTAssertEqual(adjusted.size.height, 55)
    }
}
