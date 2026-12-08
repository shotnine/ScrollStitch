import PhotosUI
import ScrollStitchCore
import SwiftUI

@MainActor
final class StitchWorkspace: ObservableObject {
    enum ImportMode: String, CaseIterable, Identifiable {
        case screenshots
        case recording

        var id: String { rawValue }

        var symbolName: String {
            switch self {
            case .screenshots: "photo.stack"
            case .recording: "record.circle"
            }
        }
    }

    enum StatusMessage: Equatable {
        case loadingScreenshots(Int)
        case loadedScreenshots(Int)
        case chooseAtLeastTwoScreenshots
        case loadingRecording
        case couldNotLoadRecording
        case recordingReady
        case chooseRecordingFirst
        case longScreenshotReady
        case readyWithGaps([Int])
        case savedToPhotos(width: Int, height: Int)
        case custom(String)
    }

    enum ProcessingState {
        case idle
        case loading(StatusMessage)
        case stitching
        case saving
        case success(StatusMessage)
        case failure(StatusMessage)

        var isBusy: Bool {
            switch self {
            case .loading, .stitching, .saving: true
            case .idle, .success, .failure: false
            }
        }

        var symbolName: String {
            switch self {
            case .idle: "checkmark.circle"
            case .loading, .stitching, .saving: "hourglass"
            case .success: "checkmark.circle.fill"
            case .failure: "exclamationmark.triangle.fill"
            }
        }

        var tint: Color {
            switch self {
            case .failure: .red
            case .success: .green
            default: .secondary
            }
        }
    }

    @Published var mode: ImportMode = .screenshots
    @Published var selectedImages: [UIImage] = []
    @Published var selectedVideoURL: URL?
    @Published var selectedVideoName: String?
    @Published var resultImage: UIImage?
    @Published var stitchPlan: StitchPlan?
    @Published var sourceFrameCount = 0
    @Published var keptFrameCount = 0
    @Published var topCrop: Double = 0
    @Published var bottomCrop: Double = 0
    @Published var state: ProcessingState = .idle

    @Published var minimumOverlap: Double = 16
    @Published var maximumOverlap: Double = 420
    @Published var mismatchThreshold: Double = 10
    @Published var frameInterval: Double = 0.45
    @Published var maximumFrameCount: Double = 60
    @Published var deduplicationThreshold: Double = 3

    private let processingOperation: StitchProcessingOperation

    init(processingOperation: @escaping StitchProcessingOperation = StitchProcessingPipeline.process) {
        self.processingOperation = processingOperation
    }

    var canStitch: Bool {
        switch mode {
        case .screenshots:
            selectedImages.count >= 2
        case .recording:
            selectedVideoURL != nil
        }
    }

    func loadImages(from items: [PhotosPickerItem]) async {
        resetStitchResult()

        guard !items.isEmpty else {
            selectedImages = []
            state = .idle
            return
        }

        selectedImages = []
        state = .loading(.loadingScreenshots(items.count))

        do {
            var images: [UIImage] = []
            for item in items {
                if let data = try await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    images.append(image.normalizedForStitching())
                }
            }

            selectedImages = images
            state = images.count >= 2
                ? .success(.loadedScreenshots(images.count))
                : .failure(.chooseAtLeastTwoScreenshots)
        } catch {
            state = .failure(.custom(error.localizedDescription))
        }
    }

    func loadVideo(from item: PhotosPickerItem?) async {
        resetStitchResult()

        guard let item else {
            selectedVideoURL = nil
            selectedVideoName = nil
            state = .idle
            return
        }

        selectedVideoURL = nil
        selectedVideoName = nil
        state = .loading(.loadingRecording)

        do {
            guard let movie = try await item.loadTransferable(type: ScreenRecordingMovie.self) else {
                state = .failure(.couldNotLoadRecording)
                return
            }

            selectedVideoURL = movie.url
            selectedVideoName = movie.url.lastPathComponent
            state = .success(.recordingReady)
        } catch {
            state = .failure(.custom(error.localizedDescription))
        }
    }

    func stitch() async {
        resetStitchResult()
        state = .stitching

        do {
            let source: StitchProcessingRequest.Source
            switch mode {
            case .screenshots:
                source = .screenshots(selectedImages)
            case .recording:
                guard let selectedVideoURL else {
                    state = .failure(.chooseRecordingFirst)
                    return
                }
                source = .recording(selectedVideoURL)
            }

            let request = StitchProcessingRequest(
                source: source,
                minimumOverlap: minimumOverlap,
                maximumOverlap: maximumOverlap,
                mismatchThreshold: mismatchThreshold,
                frameInterval: frameInterval,
                maximumFrameCount: maximumFrameCount,
                deduplicationThreshold: deduplicationThreshold
            )

            let operation = processingOperation
            let output = try await Task.detached(priority: .userInitiated) {
                try await operation(request)
            }.value

            stitchPlan = output.stitchPlan
            sourceFrameCount = output.sourceFrameCount
            keptFrameCount = output.keptFrameCount
            topCrop = Double(output.stitchPlan.topCrop)
            bottomCrop = Double(output.stitchPlan.bottomCrop)
            resultImage = output.resultImage
            let gaps = output.stitchPlan.unmatchedPairIndices
            state = .success(gaps.isEmpty ? .longScreenshotReady : .readyWithGaps(gaps))
        } catch {
            state = .failure(.custom(error.localizedDescription))
        }
    }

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

    func saveResult() async {
        guard let resultImage else { return }

        state = .saving

        do {
            let png = try await PhotoLibraryWriter.pngData(of: resultImage)
            try await PhotoLibraryWriter.save(png: png)
            state = .success(.savedToPhotos(width: Int(resultImage.size.width * resultImage.scale),
                                            height: Int(resultImage.size.height * resultImage.scale)))
        } catch {
            state = .failure(.custom(error.localizedDescription))
        }
    }

    /// Writes the result as a PNG file to share (encoded off the main thread).
    func exportResultForSharing() async -> ShareFile? {
        await exportFile(extension: "png", message: "PNG…") { image, url in
            guard let data = image.pngData() else { throw PhotoLibraryWriterError.saveFailed }
            try data.write(to: url, options: [.atomic])
        }
    }

    /// Writes the result as a PDF file to share (made off the main thread).
    func exportResultAsPDFForSharing() async -> ShareFile? {
        await exportFile(extension: "pdf", message: "PDF…") { image, url in
            try PDFLongImageExporter().export(image: image, to: url)
        }
    }

    private func exportFile(
        extension ext: String,
        message: String,
        write: @escaping @Sendable (UIImage, URL) throws -> Void
    ) async -> ShareFile? {
        guard let resultImage else { return nil }
        let previous = state
        state = .loading(.custom(message))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScrollStitch-\(Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted)))")
            .appendingPathExtension(ext)
        let box = SendableImage(image: resultImage)
        do {
            try await Task.detached(priority: .userInitiated) {
                try write(box.image, url)
            }.value
            state = previous
            return ShareFile(url: url)
        } catch {
            state = .failure(.custom(error.localizedDescription))
            return nil
        }
    }

    private func apply(_ plan: StitchPlan) {
        do {
            let image = try plan.render()
            stitchPlan = plan
            topCrop = Double(plan.topCrop)
            bottomCrop = Double(plan.bottomCrop)
            resultImage = image
            state = .success(.longScreenshotReady)
        } catch {
            state = .failure(.custom(error.localizedDescription))
        }
    }

    private func resetStitchResult() {
        resultImage = nil
        stitchPlan = nil
        sourceFrameCount = 0
        keptFrameCount = 0
        topCrop = 0
        bottomCrop = 0
    }
}

private extension UIImage {
    func normalizedForStitching() -> UIImage {
        guard imageOrientation != .up else { return self }

        let format = UIGraphicsImageRendererFormat()
        format.preferredRange = .standard
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

private struct SendableImage: @unchecked Sendable {
    let image: UIImage
}
