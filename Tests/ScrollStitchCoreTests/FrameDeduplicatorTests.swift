import XCTest
import UIKit
@testable import ScrollStitchCore

final class FrameDeduplicatorTests: XCTestCase {
    func testRemovesNearIdenticalFrames() throws {
        let first = TestImageFactory.stripedImage(width: 24, rows: [.red, .green], rowHeight: 10)
        let duplicate = TestImageFactory.stripedImage(width: 24, rows: [.red, .green], rowHeight: 10)
        let changed = TestImageFactory.stripedImage(width: 24, rows: [.green, .blue], rowHeight: 10)

        let result = try FrameDeduplicator(threshold: 1).deduplicate([first, duplicate, changed])

        XCTAssertEqual(result.count, 2)
    }

    func testKeepsFirstAndLastFrame() throws {
        let first = TestImageFactory.stripedImage(width: 24, rows: [.red, .green], rowHeight: 10)
        let duplicate = TestImageFactory.stripedImage(width: 24, rows: [.red, .green], rowHeight: 10)

        let result = try FrameDeduplicator(threshold: 1).deduplicate([first, duplicate])

        XCTAssertEqual(result.count, 2)
    }

    func testEmptyInputReturnsEmptyOutput() throws {
        let result = try FrameDeduplicator().deduplicate([])

        XCTAssertTrue(result.isEmpty)
    }
}
