import UIKit

public enum StitchPlanValidationError: Equatable, Sendable {
    case seamCountMismatch(expected: Int, actual: Int)
    case overlapExceedsAvailableHeight(pairIndex: Int, overlapHeight: Int, maximumOverlap: Int)
}

public enum StitchingError: Error, Equatable {
    case emptyInput
    case imageRenderingFailed
    case incompatibleWidths(pairIndex: Int)
    case insufficientOverlap(pairIndex: Int)
    case invalidStitchPlan(StitchPlanValidationError)
}

public struct VerticalStitcher {
    public var minimumOverlap: Int
    public var maximumOverlap: Int
    public var mismatchThreshold: Double
    public var sampleStride: Int

    public init(
        minimumOverlap: Int = 16,
        maximumOverlap: Int = 420,
        mismatchThreshold: Double = 6,
        sampleStride: Int = 3
    ) {
        self.minimumOverlap = minimumOverlap
        self.maximumOverlap = maximumOverlap
        self.mismatchThreshold = mismatchThreshold
        self.sampleStride = max(1, sampleStride)
    }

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

        let seams = try images.dropLast().enumerated().map { index, current in
            let next = images[index + 1]
            let pairIndex = index
            let overlap = try bestOverlap(between: current, and: next, pairIndex: pairIndex)
            return StitchSeam(pairIndex: pairIndex, overlapHeight: overlap)
        }

        let plan = StitchPlan(sourceImages: images, seams: seams)
        return StitchResult(image: try plan.render(), plan: plan)
    }

    private func bestOverlap(between topImage: UIImage, and bottomImage: UIImage, pairIndex: Int) throws -> Int {
        let top = try ImageRaster(image: topImage)
        let bottom = try ImageRaster(image: bottomImage)

        guard top.width == bottom.width else {
            throw StitchingError.incompatibleWidths(pairIndex: pairIndex)
        }

        let largestOverlap = min(maximumOverlap, top.height, bottom.height)
        guard largestOverlap >= minimumOverlap else {
            throw StitchingError.insufficientOverlap(pairIndex: pairIndex)
        }

        var bestHeight = 0
        var bestScore = Double.greatestFiniteMagnitude

        for overlap in minimumOverlap...largestOverlap {
            let score = top.meanDifferenceToTop(of: bottom, overlap: overlap, stride: sampleStride)
            if score < bestScore {
                bestScore = score
                bestHeight = overlap
            }
        }

        guard bestScore <= mismatchThreshold else {
            throw StitchingError.insufficientOverlap(pairIndex: pairIndex)
        }

        return bestHeight
    }

}

private struct ImageRaster {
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

    func meanDifferenceToTop(of bottom: ImageRaster, overlap: Int, stride sampleStride: Int) -> Double {
        var total = 0
        var samples = 0

        for y in stride(from: 0, to: overlap, by: sampleStride) {
            let topY = height - overlap + y
            let bottomY = y

            for x in stride(from: 0, to: width, by: sampleStride) {
                let topOffset = byteOffset(x: x, visualY: topY)
                let bottomOffset = bottom.byteOffset(x: x, visualY: bottomY)

                total += abs(Int(bytes[topOffset]) - Int(bottom.bytes[bottomOffset]))
                total += abs(Int(bytes[topOffset + 1]) - Int(bottom.bytes[bottomOffset + 1]))
                total += abs(Int(bytes[topOffset + 2]) - Int(bottom.bytes[bottomOffset + 2]))
                samples += 3
            }
        }

        guard samples > 0 else {
            return Double.greatestFiniteMagnitude
        }

        return Double(total) / Double(samples)
    }

    private func byteOffset(x: Int, visualY: Int) -> Int {
        let storageY = height - 1 - visualY
        return ((storageY * width) + x) * 4
    }
}
