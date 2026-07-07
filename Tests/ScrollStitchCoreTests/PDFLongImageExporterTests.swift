import XCTest
import UIKit
@testable import ScrollStitchCore

final class PDFLongImageExporterTests: XCTestCase {
    func testExportsReadablePDF() throws {
        let image = TestImageFactory.stripedImage(
            width: 120,
            rows: [.red, .green, .blue, .yellow],
            rowHeight: 200
        )
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("scrollstitch-pdf-test-\(UUID().uuidString)")
            .appendingPathExtension("pdf")
        defer {
            try? FileManager.default.removeItem(at: url)
        }

        try PDFLongImageExporter().export(image: image, to: url)

        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = attributes[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 100)
    }
}
