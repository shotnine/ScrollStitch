# ScrollShot-Like Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn ScrollStitch into a ScrollShot-like iPhone app where the primary workflow is selecting a system screen recording, automatically extracting useful frames, stitching a long screenshot, reviewing seams/crop, and exporting PNG/PDF.

**Architecture:** Keep `ScrollStitchCore` responsible for deterministic image analysis and stitch planning, then let the SwiftUI app own media import, processing state, review UI, and export. Replace the current Web Capture-first shell with a Record-first shell while preserving manual screenshot stitching as a fallback.

**Tech Stack:** Swift 6, SwiftUI, PhotosUI, AVFoundation, Photos, UIKit/CoreGraphics, PDFKit/CoreGraphics PDF rendering, XcodeGen, XCTest.

---

## File Structure

- Modify `Sources/ScrollStitchCore/VerticalStitcher.swift`
  - Add seam metadata output while preserving the current `stitch(_:) -> UIImage` API.
- Create `Sources/ScrollStitchCore/StitchPlan.swift`
  - Store source images, detected seams, crop bounds, and render settings.
- Create `Sources/ScrollStitchCore/FrameDeduplicator.swift`
  - Remove near-identical video frames before stitching.
- Create `Sources/ScrollStitchCore/PDFLongImageExporter.swift`
  - Render a long image into a PDF file.
- Create `Tests/ScrollStitchCoreTests/FrameDeduplicatorTests.swift`
- Create `Tests/ScrollStitchCoreTests/StitchPlanTests.swift`
- Create `Tests/ScrollStitchCoreTests/PDFLongImageExporterTests.swift`
- Modify `Sources/ScrollStitchApp/StitchWorkspace.swift`
  - Evolve into a recording-first processing model with a `StitchPlan` result.
- Modify `Sources/ScrollStitchApp/ContentView.swift`
  - Replace first tab with Record home, move manual stitching to second tab, move web capture out of the primary tab bar.
- Create `Sources/ScrollStitchApp/RecordHomeView.swift`
- Create `Sources/ScrollStitchApp/StitchReviewView.swift`
- Modify `Sources/ScrollStitchApp/SettingsView.swift`
  - Add export and cleanup preferences.
- Modify `README.md`, `docs/architecture/overview.md`, and `docs/testing/manual-checklist.md`.

## Task 1: Add Seam Metadata And Stitch Plans

**Files:**
- Modify: `Sources/ScrollStitchCore/VerticalStitcher.swift`
- Create: `Sources/ScrollStitchCore/StitchPlan.swift`
- Test: `Tests/ScrollStitchCoreTests/StitchPlanTests.swift`

- [ ] **Step 1: Write failing tests for seam metadata and crop rendering**

Create `Tests/ScrollStitchCoreTests/StitchPlanTests.swift`:

```swift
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
```

- [ ] **Step 2: Run the new test and verify it fails**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/StitchPlanTests -quiet test
```

Expected: compile failure because `stitchWithPlan`, `StitchPlan`, and seam types do not exist.

- [ ] **Step 3: Add `StitchPlan` and render support**

Create `Sources/ScrollStitchCore/StitchPlan.swift`:

```swift
import UIKit

public struct StitchResult {
    public let image: UIImage
    public let plan: StitchPlan

    public init(image: UIImage, plan: StitchPlan) {
        self.image = image
        self.plan = plan
    }
}

public struct StitchSeam: Equatable {
    public let pairIndex: Int
    public let overlapHeight: Int
    public var manualAdjustment: Int

    public init(pairIndex: Int, overlapHeight: Int, manualAdjustment: Int = 0) {
        self.pairIndex = pairIndex
        self.overlapHeight = overlapHeight
        self.manualAdjustment = manualAdjustment
    }

    public var effectiveOverlap: Int {
        max(0, overlapHeight + manualAdjustment)
    }
}

public struct StitchPlan {
    public var sourceImages: [UIImage]
    public var seams: [StitchSeam]
    public var topCrop: CGFloat
    public var bottomCrop: CGFloat

    public init(
        sourceImages: [UIImage],
        seams: [StitchSeam],
        topCrop: CGFloat = 0,
        bottomCrop: CGFloat = 0
    ) {
        self.sourceImages = sourceImages
        self.seams = seams
        self.topCrop = max(0, topCrop)
        self.bottomCrop = max(0, bottomCrop)
    }

    public func render() throws -> UIImage {
        guard var stitched = sourceImages.first else {
            throw StitchingError.emptyInput
        }

        for (index, image) in sourceImages.dropFirst().enumerated() {
            let seam = seams[index]
            stitched = try render(stitched, followedBy: image, overlap: seam.effectiveOverlap)
        }

        return try crop(stitched)
    }

    private func render(_ top: UIImage, followedBy bottom: UIImage, overlap: Int) throws -> UIImage {
        let width = max(top.size.width, bottom.size.width)
        let height = top.size.height + bottom.size.height - CGFloat(overlap)
        let size = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = top.scale
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            top.draw(in: CGRect(origin: .zero, size: top.size))
            bottom.draw(in: CGRect(
                x: 0,
                y: top.size.height - CGFloat(overlap),
                width: bottom.size.width,
                height: bottom.size.height
            ))
        }
    }

    private func crop(_ image: UIImage) throws -> UIImage {
        let availableHeight = max(1, image.size.height - topCrop - bottomCrop)
        let outputSize = CGSize(width: image.size.width, height: availableHeight)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: outputSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(
                x: 0,
                y: -topCrop,
                width: image.size.width,
                height: image.size.height
            ))
        }
    }
}
```

- [ ] **Step 4: Expose `stitchWithPlan` from `VerticalStitcher`**

Modify `Sources/ScrollStitchCore/VerticalStitcher.swift`:

```swift
public func stitch(_ images: [UIImage]) throws -> UIImage {
    try stitchWithPlan(images).image
}

public func stitchWithPlan(_ images: [UIImage]) throws -> StitchResult {
    guard images.first != nil else {
        throw StitchingError.emptyInput
    }

    guard images.count > 1 else {
        let plan = StitchPlan(sourceImages: images, seams: [])
        return StitchResult(image: try plan.render(), plan: plan)
    }

    var seams: [StitchSeam] = []
    var stitched = images[0]

    for (index, next) in images.dropFirst().enumerated() {
        let overlap = try bestOverlap(between: stitched, and: next, pairIndex: index)
        seams.append(StitchSeam(pairIndex: index, overlapHeight: overlap))
        stitched = try render(stitched, followedBy: next, overlap: overlap)
    }

    let plan = StitchPlan(sourceImages: images, seams: seams)
    return StitchResult(image: stitched, plan: plan)
}
```

Keep the existing private `bestOverlap` and `render` methods unchanged.

- [ ] **Step 5: Run seam tests**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/StitchPlanTests -quiet test
```

Expected: `StitchPlanTests` passes.

- [ ] **Step 6: Run existing core tests**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet test
```

Expected: all core tests pass.

- [ ] **Step 7: Commit**

```bash
git add Sources/ScrollStitchCore/VerticalStitcher.swift Sources/ScrollStitchCore/StitchPlan.swift Tests/ScrollStitchCoreTests/StitchPlanTests.swift
git commit -m "Add stitch plans with seam metadata"
```

## Task 2: Add Frame Deduplication

**Files:**
- Create: `Sources/ScrollStitchCore/FrameDeduplicator.swift`
- Test: `Tests/ScrollStitchCoreTests/FrameDeduplicatorTests.swift`

- [ ] **Step 1: Write failing deduplication tests**

Create `Tests/ScrollStitchCoreTests/FrameDeduplicatorTests.swift`:

```swift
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
```

- [ ] **Step 2: Run the new test and verify it fails**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/FrameDeduplicatorTests -quiet test
```

Expected: compile failure because `FrameDeduplicator` does not exist.

- [ ] **Step 3: Implement `FrameDeduplicator`**

Create `Sources/ScrollStitchCore/FrameDeduplicator.swift`:

```swift
import UIKit

public struct FrameDeduplicator {
    public var threshold: Double
    public var sampleStride: Int

    public init(threshold: Double = 3, sampleStride: Int = 8) {
        self.threshold = threshold
        self.sampleStride = max(1, sampleStride)
    }

    public func deduplicate(_ images: [UIImage]) throws -> [UIImage] {
        guard images.count > 2 else { return images }

        var kept: [UIImage] = [images[0]]

        for image in images.dropFirst().dropLast() {
            guard let previous = kept.last else { continue }
            let score = try meanDifference(previous, image)
            if score > threshold {
                kept.append(image)
            }
        }

        if let last = images.last {
            kept.append(last)
        }

        return kept
    }

    private func meanDifference(_ left: UIImage, _ right: UIImage) throws -> Double {
        let leftRaster = try DeduplicationRaster(image: left)
        let rightRaster = try DeduplicationRaster(image: right)

        guard leftRaster.width == rightRaster.width,
              leftRaster.height == rightRaster.height else {
            return Double.greatestFiniteMagnitude
        }

        var total = 0
        var samples = 0

        for y in stride(from: 0, to: leftRaster.height, by: sampleStride) {
            for x in stride(from: 0, to: leftRaster.width, by: sampleStride) {
                let offset = leftRaster.byteOffset(x: x, y: y)
                total += abs(Int(leftRaster.bytes[offset]) - Int(rightRaster.bytes[offset]))
                total += abs(Int(leftRaster.bytes[offset + 1]) - Int(rightRaster.bytes[offset + 1]))
                total += abs(Int(leftRaster.bytes[offset + 2]) - Int(rightRaster.bytes[offset + 2]))
                samples += 3
            }
        }

        guard samples > 0 else { return Double.greatestFiniteMagnitude }
        return Double(total) / Double(samples)
    }
}

private struct DeduplicationRaster {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(image: UIImage) throws {
        width = max(1, Int(image.size.width.rounded()))
        height = max(1, Int(image.size.height.rounded()))

        var data = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw StitchingError.imageRenderingFailed
        }

        guard let cgImage = image.cgImage else {
            throw StitchingError.imageRenderingFailed
        }

        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        bytes = data
    }

    func byteOffset(x: Int, y: Int) -> Int {
        ((y * width) + x) * 4
    }
}
```

- [ ] **Step 4: Run deduplication tests**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/FrameDeduplicatorTests -quiet test
```

Expected: `FrameDeduplicatorTests` passes.

- [ ] **Step 5: Commit**

```bash
git add Sources/ScrollStitchCore/FrameDeduplicator.swift Tests/ScrollStitchCoreTests/FrameDeduplicatorTests.swift
git commit -m "Add frame deduplication"
```

## Task 3: Add PDF Export

**Files:**
- Create: `Sources/ScrollStitchCore/PDFLongImageExporter.swift`
- Test: `Tests/ScrollStitchCoreTests/PDFLongImageExporterTests.swift`

- [ ] **Step 1: Write failing PDF export test**

Create `Tests/ScrollStitchCoreTests/PDFLongImageExporterTests.swift`:

```swift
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

        try PDFLongImageExporter().export(image: image, to: url)

        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = attributes[.size] as? Int ?? 0
        XCTAssertGreaterThan(size, 100)
        try FileManager.default.removeItem(at: url)
    }
}
```

- [ ] **Step 2: Run the PDF test and verify it fails**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/PDFLongImageExporterTests -quiet test
```

Expected: compile failure because `PDFLongImageExporter` does not exist.

- [ ] **Step 3: Implement PDF exporter**

Create `Sources/ScrollStitchCore/PDFLongImageExporter.swift`:

```swift
import UIKit

public struct PDFLongImageExporter {
    public var pageWidth: CGFloat

    public init(pageWidth: CGFloat = 612) {
        self.pageWidth = pageWidth
    }

    public func export(image: UIImage, to url: URL) throws {
        let scale = pageWidth / image.size.width
        let pageHeight = min(792, image.size.height * scale)
        let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        try renderer.writePDF(to: url) { context in
            var sourceY: CGFloat = 0
            let sourcePageHeight = pageHeight / scale

            while sourceY < image.size.height {
                context.beginPage()
                let drawRect = CGRect(
                    x: 0,
                    y: -sourceY * scale,
                    width: image.size.width * scale,
                    height: image.size.height * scale
                )

                context.cgContext.saveGState()
                context.cgContext.clip(to: pageRect)
                image.draw(in: drawRect)
                context.cgContext.restoreGState()

                sourceY += sourcePageHeight
            }
        }
    }
}
```

- [ ] **Step 4: Run PDF tests**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:ScrollStitchCoreTests/PDFLongImageExporterTests -quiet test
```

Expected: `PDFLongImageExporterTests` passes.

- [ ] **Step 5: Commit**

```bash
git add Sources/ScrollStitchCore/PDFLongImageExporter.swift Tests/ScrollStitchCoreTests/PDFLongImageExporterTests.swift
git commit -m "Add PDF export for long screenshots"
```

## Task 4: Upgrade Processing Workspace

**Files:**
- Modify: `Sources/ScrollStitchApp/StitchWorkspace.swift`
- Test: covered by core tests and manual simulator test.

- [ ] **Step 1: Replace image-only result state with plan-aware state**

Modify `Sources/ScrollStitchApp/StitchWorkspace.swift` published properties:

```swift
@Published var resultImage: UIImage?
@Published var stitchPlan: StitchPlan?
@Published var sourceFrameCount = 0
@Published var keptFrameCount = 0
@Published var topCrop: Double = 0
@Published var bottomCrop: Double = 0
```

Keep `resultImage` so existing preview and save code compiles during the migration.

- [ ] **Step 2: Add deduplication settings**

Add near the existing settings:

```swift
@Published var deduplicationThreshold: Double = 3
@Published var scrollIndicatorCleanupWidth: Double = 0
```

- [ ] **Step 3: Update `stitch()` to produce `StitchPlan`**

Replace the body after `sourceImages` is resolved:

```swift
let deduplicator = FrameDeduplicator(threshold: deduplicationThreshold)
let cleanedImages: [UIImage]
if mode == .recording {
    sourceFrameCount = sourceImages.count
    cleanedImages = try deduplicator.deduplicate(sourceImages)
    keptFrameCount = cleanedImages.count
} else {
    sourceFrameCount = sourceImages.count
    cleanedImages = sourceImages
    keptFrameCount = sourceImages.count
}

let stitcher = VerticalStitcher(
    minimumOverlap: Int(minimumOverlap),
    maximumOverlap: Int(maximumOverlap),
    mismatchThreshold: mismatchThreshold,
    sampleStride: 3
)
let result = try stitcher.stitchWithPlan(cleanedImages)
stitchPlan = result.plan
resultImage = result.image
state = .success("Long screenshot is ready")
```

- [ ] **Step 4: Add crop and seam update methods**

Add:

```swift
func updateCrop(top: Double, bottom: Double) {
    guard var plan = stitchPlan else { return }
    plan.topCrop = CGFloat(max(0, top))
    plan.bottomCrop = CGFloat(max(0, bottom))
    apply(plan)
}

func adjustSeam(pairIndex: Int, delta: Int) {
    guard var plan = stitchPlan,
          let index = plan.seams.firstIndex(where: { $0.pairIndex == pairIndex }) else {
        return
    }

    plan.seams[index].manualAdjustment += delta
    apply(plan)
}

private func apply(_ plan: StitchPlan) {
    do {
        stitchPlan = plan
        resultImage = try plan.render()
        state = .success("Long screenshot is ready")
    } catch {
        state = .failure(error.localizedDescription)
    }
}
```

- [ ] **Step 5: Run app build**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet build
```

Expected: build succeeds.

- [ ] **Step 6: Commit**

```bash
git add Sources/ScrollStitchApp/StitchWorkspace.swift
git commit -m "Make stitching workspace plan-aware"
```

## Task 5: Replace Primary UI With Record-First Flow

**Files:**
- Create: `Sources/ScrollStitchApp/RecordHomeView.swift`
- Modify: `Sources/ScrollStitchApp/ContentView.swift`

- [ ] **Step 1: Extract existing manual view**

In `Sources/ScrollStitchApp/ContentView.swift`, rename the private `MediaStitchView` to `ManualStitchView` and keep its body intact.

- [ ] **Step 2: Create `RecordHomeView`**

Create `Sources/ScrollStitchApp/RecordHomeView.swift`:

```swift
import PhotosUI
import SwiftUI

struct RecordHomeView: View {
    @ObservedObject var workspace: StitchWorkspace
    @State private var videoItem: PhotosPickerItem?
    @State private var isShowingReview = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    recordingTips
                    recordingPicker
                    processingStatus
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("ScrollStitch")
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .navigationDestination(isPresented: $isShowingReview) {
                StitchReviewView(workspace: workspace)
            }
            .onChange(of: videoItem) { _, newValue in
                Task {
                    workspace.mode = .recording
                    await workspace.loadVideo(from: newValue)
                }
            }
            .onChange(of: workspace.resultImage) { _, newValue in
                isShowingReview = newValue != nil
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Record once. Stitch automatically.", systemImage: "record.circle")
                .font(.title2.weight(.semibold))
            Text("Use iOS Screen Recording, scroll the page steadily, then choose the recording here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var recordingTips: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Start slightly above the content", systemImage: "1.circle")
            Label("Scroll at a steady speed", systemImage: "2.circle")
            Label("Stop after the final row is visible", systemImage: "3.circle")
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var recordingPicker: some View {
        PhotosPicker(selection: $videoItem, matching: .videos) {
            Label("Choose Recording", systemImage: "film.stack")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
    }

    @ViewBuilder
    private var processingStatus: some View {
        if workspace.state.isBusy {
            ProgressView(workspace.state.message)
        } else {
            Label(workspace.state.message, systemImage: workspace.state.symbolName)
                .font(.footnote)
                .foregroundStyle(workspace.state.tint)
        }
    }

    private var bottomBar: some View {
        Button {
            Task { await workspace.stitch() }
        } label: {
            Label("Generate Long Screenshot", systemImage: "wand.and.stars")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!workspace.canStitch || workspace.state.isBusy)
        .padding()
        .background(.bar)
    }
}
```

- [ ] **Step 3: Update `ContentView` tab structure**

Modify `Sources/ScrollStitchApp/ContentView.swift`:

```swift
struct ContentView: View {
    @StateObject private var workspace = StitchWorkspace()

    var body: some View {
        TabView {
            RecordHomeView(workspace: workspace)
                .tabItem {
                    Label("Record", systemImage: "record.circle")
                }

            ManualStitchView(workspace: workspace)
                .tabItem {
                    Label("Manual", systemImage: "photo.stack")
                }

            SettingsView(workspace: workspace)
                .tabItem {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
        }
    }
}
```

Remove `@StateObject private var webSession = WebCaptureSession()` from `ContentView`.

- [ ] **Step 4: Build**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet build
```

Expected: build succeeds.

- [ ] **Step 5: Commit**

```bash
git add Sources/ScrollStitchApp/ContentView.swift Sources/ScrollStitchApp/RecordHomeView.swift
git commit -m "Make recording the primary workflow"
```

## Task 6: Add Stitch Review UI

**Files:**
- Create: `Sources/ScrollStitchApp/StitchReviewView.swift`
- Modify: `Sources/ScrollStitchApp/RecordHomeView.swift`

- [ ] **Step 1: Create `StitchReviewView`**

Create `Sources/ScrollStitchApp/StitchReviewView.swift`:

```swift
import SwiftUI

struct StitchReviewView: View {
    @ObservedObject var workspace: StitchWorkspace
    @State private var shareFile: ShareFile?
    @State private var selectedSeamIndex = 0

    var body: some View {
        VStack(spacing: 0) {
            if let image = workspace.resultImage {
                ResultPreview(image: image)
                    .padding()
            } else {
                ContentUnavailableView("No Result", systemImage: "doc.viewfinder")
            }

            tools
        }
        .navigationTitle("Review")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Task { await workspace.saveResult() }
                }
                .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            }
        }
        .sheet(item: $shareFile) { file in
            ShareSheet(items: [file.url])
        }
    }

    private var tools: some View {
        VStack(spacing: 12) {
            cropControls
            seamControls
            exportControls
        }
        .padding()
        .background(.bar)
    }

    private var cropControls: some View {
        VStack(spacing: 8) {
            SliderRow(title: "Top crop", value: $workspace.topCrop, range: 0...240, step: 1, unit: "pt") {
                workspace.updateCrop(top: workspace.topCrop, bottom: workspace.bottomCrop)
            }
            SliderRow(title: "Bottom crop", value: $workspace.bottomCrop, range: 0...240, step: 1, unit: "pt") {
                workspace.updateCrop(top: workspace.topCrop, bottom: workspace.bottomCrop)
            }
        }
    }

    @ViewBuilder
    private var seamControls: some View {
        if let seams = workspace.stitchPlan?.seams, !seams.isEmpty {
            Stepper("Seam \(selectedSeamIndex + 1)", value: $selectedSeamIndex, in: 0...(seams.count - 1))
            HStack {
                Button {
                    workspace.adjustSeam(pairIndex: seams[selectedSeamIndex].pairIndex, delta: -1)
                } label: {
                    Label("Up", systemImage: "arrow.up")
                }

                Button {
                    workspace.adjustSeam(pairIndex: seams[selectedSeamIndex].pairIndex, delta: 1)
                } label: {
                    Label("Down", systemImage: "arrow.down")
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private var exportControls: some View {
        HStack(spacing: 10) {
            Button {
                Task { await workspace.saveResult() }
            } label: {
                Label("Save", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                shareFile = workspace.exportResultForSharing()
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .frame(width: 44, height: 34)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Share PNG")
        }
        .disabled(workspace.resultImage == nil || workspace.state.isBusy)
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.rounded()))\(unit)")
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range, step: step)
                .onChange(of: value) { _, _ in onChange() }
        }
        .font(.footnote)
    }
}
```

- [ ] **Step 2: Resolve `SliderRow` naming conflicts**

If `SettingsView.swift` has a private `SliderRow`, keep both types private to their files. If the compiler reports an invalid redeclaration, rename the review version to `ReviewSliderRow` and update the references in `StitchReviewView`.

- [ ] **Step 3: Build**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet build
```

Expected: build succeeds.

- [ ] **Step 4: Commit**

```bash
git add Sources/ScrollStitchApp/StitchReviewView.swift Sources/ScrollStitchApp/RecordHomeView.swift
git commit -m "Add stitch review controls"
```

## Task 7: Add PDF Sharing From Review

**Files:**
- Modify: `Sources/ScrollStitchApp/StitchWorkspace.swift`
- Modify: `Sources/ScrollStitchApp/StitchReviewView.swift`

- [ ] **Step 1: Add PDF export method to workspace**

Add to `Sources/ScrollStitchApp/StitchWorkspace.swift`:

```swift
func exportResultAsPDFForSharing() -> ShareFile? {
    guard let resultImage else { return nil }

    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("ScrollStitch-\(UUID().uuidString)")
        .appendingPathExtension("pdf")

    do {
        try PDFLongImageExporter().export(image: resultImage, to: url)
        return ShareFile(url: url)
    } catch {
        state = .failure(error.localizedDescription)
        return nil
    }
}
```

- [ ] **Step 2: Add PDF button to review export controls**

Modify `exportControls` in `Sources/ScrollStitchApp/StitchReviewView.swift`:

```swift
Button {
    shareFile = workspace.exportResultAsPDFForSharing()
} label: {
    Image(systemName: "doc.richtext")
        .frame(width: 44, height: 34)
}
.buttonStyle(.bordered)
.accessibilityLabel("Share PDF")
```

Place the PDF button after the PNG share button.

- [ ] **Step 3: Build**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet build
```

Expected: build succeeds.

- [ ] **Step 4: Commit**

```bash
git add Sources/ScrollStitchApp/StitchWorkspace.swift Sources/ScrollStitchApp/StitchReviewView.swift
git commit -m "Add PDF sharing from review"
```

## Task 8: Update Settings And Documentation

**Files:**
- Modify: `Sources/ScrollStitchApp/SettingsView.swift`
- Modify: `README.md`
- Modify: `docs/architecture/overview.md`
- Modify: `docs/testing/manual-checklist.md`

- [ ] **Step 1: Add deduplication slider to settings**

In `Sources/ScrollStitchApp/SettingsView.swift`, add this row under the recording section:

```swift
SliderRow(
    title: "Duplicate threshold",
    value: $workspace.deduplicationThreshold,
    range: 0...20,
    step: 1,
    unit: ""
)
```

- [ ] **Step 2: Update README scope**

Update `README.md` to say:

```markdown
ScrollStitch is an open-source iPhone app for turning a scrolling screen recording into a long screenshot.

Primary workflow:

1. Use iOS Screen Recording while scrolling the target page.
2. Choose the recording in ScrollStitch.
3. Let ScrollStitch extract useful frames, remove duplicates, match overlaps, and render one long screenshot.
4. Review, crop, adjust seams, then save or export PNG/PDF.
```

Keep the iOS boundary section explaining that the app does not auto-scroll other apps.

- [ ] **Step 3: Update manual checklist**

Add to `docs/testing/manual-checklist.md`:

```markdown
## Recording Flow

- Record a long webpage with iOS Screen Recording.
- Import the recording from the Record tab.
- Generate a long screenshot.
- Open Review.
- Adjust top and bottom crop.
- Nudge one seam.
- Save PNG to Photos.
- Share PDF through the system share sheet.
```

- [ ] **Step 4: Build and test**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet test
```

Expected: all tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/ScrollStitchApp/SettingsView.swift README.md docs/architecture/overview.md docs/testing/manual-checklist.md
git commit -m "Document recording-first workflow"
```

## Task 9: Simulator And Device Verification

**Files:**
- No source edits unless verification reveals defects.

- [ ] **Step 1: Run full simulator test**

Run:

```bash
xcodegen generate
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -quiet test
```

Expected: exit code 0.

- [ ] **Step 2: Build and run simulator app**

Use XcodeBuildMCP:

```text
session_show_defaults
build_run_sim
snapshot_ui
```

Expected UI: `Record` tab is selected, `Choose Recording` exists, `Manual` and `Settings` tabs exist.

- [ ] **Step 3: Build for connected device**

Run:

```bash
xcodebuild -project ScrollStitch.xcodeproj -scheme ScrollStitch -destination 'id=1E03A800-E36A-5CCE-8F7E-CC4A869061E0' -configuration Debug -quiet build
```

Expected: exit code 0.

- [ ] **Step 4: Install on connected device**

Run:

```bash
xcrun devicectl device install app --device 1E03A800-E36A-5CCE-8F7E-CC4A869061E0 /Users/ronnycao/Library/Developer/Xcode/DerivedData/ScrollStitch-gizqhrmhlmejklgnwtambahfysib/Build/Products/Debug-iphoneos/ScrollStitch.app
```

Expected: `App installed` for `com.ronnycao.ScrollStitch`.

- [ ] **Step 5: Launch on connected device**

Run:

```bash
xcrun devicectl device process launch --device 1E03A800-E36A-5CCE-8F7E-CC4A869061E0 com.ronnycao.ScrollStitch
```

Expected: app launches on the device.

- [ ] **Step 6: Final commit if verification fixes were needed**

If defects were fixed during verification:

```bash
git add <changed-files>
git commit -m "Fix recording workflow verification issues"
```

If no files changed, skip this step.

## Self-Review

- Spec coverage:
  - Record-guided home flow: Task 5.
  - Video import and automatic stitching: Tasks 1, 2, and 4.
  - Review and micro-adjust: Tasks 1, 4, and 6.
  - PNG export: existing code reused in Tasks 6 and 7.
  - PDF export: Tasks 3 and 7.
  - Manual fallback: Task 5 keeps and renames the manual flow.
  - Settings and docs: Task 8.
  - Simulator/device verification: Task 9.
- Placeholder scan: no placeholder markers are used.
- Type consistency:
  - `StitchResult`, `StitchPlan`, `StitchSeam`, `FrameDeduplicator`, and `PDFLongImageExporter` are introduced before app code depends on them.
  - `StitchWorkspace` owns `stitchPlan`, crop values, seam adjustments, and export methods used by `StitchReviewView`.
