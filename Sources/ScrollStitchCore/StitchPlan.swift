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
    /// Rows at the top of the next image that are not drawn (status bar, browser bars).
    public var topSkip: Int
    /// No overlap was found; the images were joined end to end.
    public var isUnmatched: Bool

    public init(pairIndex: Int, overlapHeight: Int, manualAdjustment: Int = 0, topSkip: Int = 0, isUnmatched: Bool = false) {
        self.pairIndex = pairIndex
        self.overlapHeight = overlapHeight
        self.manualAdjustment = manualAdjustment
        self.topSkip = max(0, topSkip)
        self.isUnmatched = isUnmatched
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

    public var unmatchedPairIndices: [Int] {
        seams.filter(\.isUnmatched).map(\.pairIndex)
    }

    /// Draws every image once into the final canvas. Each image is placed `overlap` rows above the
    /// bottom of the previous one and drawn from `topSkip` down, covering what is below it.
    public func render() throws -> UIImage {
        guard let first = sourceImages.first else {
            throw StitchingError.emptyInput
        }

        let expectedSeamCount = sourceImages.count - 1
        guard seams.count == expectedSeamCount else {
            throw StitchingError.invalidStitchPlan(.seamCountMismatch(
                expected: expectedSeamCount,
                actual: seams.count
            ))
        }

        var placements: [(image: UIImage, skip: CGFloat, y: CGFloat)] = [(first, 0, 0)]
        var end = first.size.height
        var width = first.size.width
        for (index, image) in sourceImages.dropFirst().enumerated() {
            let seam = seams[index]
            let overlap = seam.effectiveOverlap
            let maximumOverlap = Int(min(end, image.size.height).rounded(.down))
            guard overlap <= maximumOverlap else {
                throw StitchingError.invalidStitchPlan(.overlapExceedsAvailableHeight(
                    pairIndex: seam.pairIndex,
                    overlapHeight: overlap,
                    maximumOverlap: maximumOverlap
                ))
            }
            let y = end - CGFloat(overlap)
            let skip = min(CGFloat(seam.topSkip), image.size.height)
            placements.append((image, skip, y + skip))
            end = y + image.size.height
            width = max(width, image.size.width)
        }

        let height = max(1, end - topCrop - bottomCrop)
        let format = UIGraphicsImageRendererFormat()
        format.scale = first.scale
        format.opaque = true
        // 8-bit sRGB. The default can pick extended range (16-bit float), which doubles memory and
        // gives PNGs that many viewers show as black.
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.image { context in
            let cg = context.cgContext
            for placement in placements {
                let image = placement.image
                let visible = image.size.height - placement.skip
                guard visible > 0 else { continue }
                cg.saveGState()
                cg.clip(to: CGRect(x: 0, y: placement.y - topCrop, width: image.size.width, height: visible))
                image.draw(in: CGRect(
                    x: 0,
                    y: placement.y - placement.skip - topCrop,
                    width: image.size.width,
                    height: image.size.height
                ))
                cg.restoreGState()
            }
        }
    }
}
