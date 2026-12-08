import Photos
import UIKit

enum PhotoLibraryWriter {
    /// PNG bytes of the image, encoded off the main thread.
    static func pngData(of image: UIImage) async throws -> Data {
        let box = UncheckedImage(image: image)
        guard let data = await Task.detached(priority: .userInitiated, operation: { box.image.pngData() }).value else {
            throw PhotoLibraryWriterError.saveFailed
        }
        return data
    }

    /// Saves PNG bytes as they are. Saving a UIImage lets Photos re-encode it as JPEG/HEIC, which
    /// can't hold very tall images (JPEG stops at 65,535 px).
    static func save(png: Data) async throws {
        let status = await addOnlyAuthorizationStatus()
        guard status == .authorized || status == .limited else {
            throw PhotoLibraryWriterError.notAuthorized
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = "public.png"
                options.originalFilename = "ScrollStitch.png"
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: options)
            } completionHandler: { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoLibraryWriterError.saveFailed)
                }
            }
        }
    }

    private static func addOnlyAuthorizationStatus() async -> PHAuthorizationStatus {
        let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        guard current == .notDetermined else {
            return current
        }

        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status)
            }
        }
    }
}

private struct UncheckedImage: @unchecked Sendable {
    let image: UIImage
}

enum PhotoLibraryWriterError: LocalizedError {
    case notAuthorized
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .notAuthorized:
            "Photos permission is needed to save the long screenshot."
        case .saveFailed:
            "The image could not be saved to Photos."
        }
    }
}
