import UIKit

/// Writes a long image as a PDF of a few tall pages, at full resolution. Each page holds one slice of
/// the image (embedded once), and is at most 200 inches tall, the largest page Acrobat opens.
public struct PDFLongImageExporter {
    /// Page width in points. Default: the image width at 3 px per point (an iPhone screen's width).
    public var pageWidth: CGFloat?
    public var maximumPageHeight: CGFloat = 14_400

    public init(pageWidth: CGFloat? = nil) {
        self.pageWidth = pageWidth
    }

    public func export(image: UIImage, to url: URL) throws {
        guard let cgImage = image.cgImage else { throw StitchingError.imageRenderingFailed }
        let pixelWidth = CGFloat(cgImage.width), pixelHeight = CGFloat(cgImage.height)
        let width = pageWidth ?? max(1, pixelWidth / 3)
        let pointsPerPixel = width / pixelWidth
        let slicePixels = max(1, (maximumPageHeight / pointsPerPixel).rounded(.down))

        let firstHeight = min(maximumPageHeight, pixelHeight * pointsPerPixel)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: width, height: firstHeight))
        try renderer.writePDF(to: url) { context in
            var top: CGFloat = 0
            while top < pixelHeight {
                let rows = min(slicePixels, pixelHeight - top)
                let pageRect = CGRect(x: 0, y: 0, width: width, height: rows * pointsPerPixel)
                context.beginPage(withBounds: pageRect, pageInfo: [:])
                if let slice = cgImage.cropping(to: CGRect(x: 0, y: top, width: pixelWidth, height: rows)) {
                    UIImage(cgImage: slice).draw(in: pageRect)
                }
                top += rows
            }
        }
    }
}
