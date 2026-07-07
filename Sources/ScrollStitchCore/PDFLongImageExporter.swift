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
