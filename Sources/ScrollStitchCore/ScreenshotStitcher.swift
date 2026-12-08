import UIKit

/// Stitches screenshots (or video frames) of a scrolled page: finds how far each one scrolled, drops the
/// status bar and toolbars at the seams, and crops the last toolbar.
public struct ScreenshotStitcher {
    public var matcher = ScreenshotMatcher()
    /// Width of the grayscale copies used for matching.
    public var matchWidth = 192

    public init() {}

    public func stitchWithPlan(_ images: [UIImage]) throws -> StitchResult {
        guard !images.isEmpty else { throw StitchingError.emptyInput }
        let gray = try images.map { try grayCopy(of: $0) }
        let bands = matcher.fixedBands(gray)

        var seams: [StitchSeam] = []
        var lastFooter = bands.footer
        for index in 0..<(images.count - 1) {
            let height = gray[index + 1].height
            if let match = matcher.match(gray[index], gray[index + 1], header: bands.header, footer: bands.footer) {
                // Row y of the next image sits at row y + offset of the previous one.
                seams.append(StitchSeam(
                    pairIndex: index,
                    overlapHeight: gray[index].height - match.offset,
                    topSkip: match.isDuplicate ? height : match.seamRow
                ))
                if !match.isDuplicate { lastFooter = max(bands.footer, match.previousFooter) }
            } else {
                // No overlap found: put the next image's content right after this one's content.
                seams.append(StitchSeam(
                    pairIndex: index,
                    overlapHeight: min(gray[index].height, height, bands.header + bands.footer),
                    topSkip: bands.header,
                    isUnmatched: true
                ))
            }
        }

        let bottomCrop = images.count > 1 ? CGFloat(min(lastFooter, gray[gray.count - 1].height / 3)) : 0
        let plan = StitchPlan(sourceImages: images, seams: seams, topCrop: 0, bottomCrop: bottomCrop)
        return StitchResult(image: try plan.render(), plan: plan)
    }

    /// Full-height grayscale copy, `matchWidth` pixels wide (rows are what matter for vertical scrolling).
    private func grayCopy(of image: UIImage) throws -> GrayImage {
        guard let cgImage = image.cgImage else { throw StitchingError.imageRenderingFailed }
        let width = matchWidth
        let height = max(1, Int(image.size.height.rounded()))  // points, like StitchPlan
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw StitchingError.imageRenderingFailed }
        // CGContext rows start at the top of memory, matching image rows top to bottom.
        return GrayImage(width: width, height: height, pixels: pixels)
    }
}

extension StitchingError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .emptyInput: "No images to stitch."
        case .imageRenderingFailed: "Couldn't read one of the images."
        case .incompatibleWidths(let pair): "Images \(pair + 1) and \(pair + 2) have different widths."
        case .insufficientOverlap(let pair): "Couldn't find where images \(pair + 1) and \(pair + 2) overlap."
        case .invalidStitchPlan: "The seam adjustments don't fit. Undo the last change."
        }
    }
}
