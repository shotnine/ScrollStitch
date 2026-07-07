import UIKit

public struct FrameDeduplicator {
    public var threshold: Double
    public var sampleStride: Int

    public init(threshold: Double = 3, sampleStride: Int = 8) {
        self.threshold = threshold
        self.sampleStride = max(1, sampleStride)
    }

    public func deduplicate(_ images: [UIImage]) throws -> [UIImage] {
        guard images.count > 2 else {
            return images
        }

        var kept: [UIImage] = [images[0]]

        for image in images.dropFirst().dropLast() {
            guard let previous = kept.last else {
                continue
            }

            if try shouldKeep(image, after: previous) {
                kept.append(image)
            }
        }

        if let last = images.last {
            kept.append(last)
        }

        return kept
    }

    public func shouldKeep(_ image: UIImage, after previous: UIImage) throws -> Bool {
        try meanDifference(previous, image) > threshold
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

        guard samples > 0 else {
            return Double.greatestFiniteMagnitude
        }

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
