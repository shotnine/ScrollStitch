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

        let expectedSeamCount = sourceImages.count - 1
        guard seams.count == expectedSeamCount else {
            throw StitchingError.invalidStitchPlan(.seamCountMismatch(
                expected: expectedSeamCount,
                actual: seams.count
            ))
        }

        for (index, image) in sourceImages.dropFirst().enumerated() {
            let seam = seams[index]
            let overlap = seam.effectiveOverlap
            let maximumOverlap = Int(min(stitched.size.height, image.size.height).rounded(.down))
            guard overlap <= maximumOverlap else {
                throw StitchingError.invalidStitchPlan(.overlapExceedsAvailableHeight(
                    pairIndex: seam.pairIndex,
                    overlapHeight: overlap,
                    maximumOverlap: maximumOverlap
                ))
            }

            stitched = try render(stitched, followedBy: image, overlap: overlap)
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
