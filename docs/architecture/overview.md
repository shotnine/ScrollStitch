# Architecture Overview

ScrollStitch is split into a reusable stitching/export framework and a native iOS app shell. The app is recording-first: users make an iOS Screen Recording while scrolling, import the saved video, review the stitched result, and export PNG or PDF.

## Targets

- `ScrollStitchCore`: framework with page capture planning, video frame sampling policy, frame deduplication, stitch planning, image rendering, and PDF export.
- `ScrollStitch`: SwiftUI app for recording import, manual screenshot import, review, saving, and sharing.
- `ScrollStitchCoreTests`: iOS simulator unit tests for core behavior.

## Recording-First Pipeline

1. The user records scrolling content with iOS Screen Recording.
2. `RecordHomeView` imports the selected video from Photos.
3. `VideoFrameExtractor` samples frames with AVFoundation using `VideoFrameSamplingPolicy`.
4. `FrameDeduplicator` removes near-identical adjacent frames before stitching.
5. `VerticalStitcher` compares adjacent frames, detects vertical overlaps, and returns a `StitchPlan`.
6. `StitchPlan` stores the source frames, seam metadata, manual seam adjustments, and top/bottom crop bounds.
7. The plan renders one long screenshot for preview and review.
8. `StitchReviewView` lets the user crop the top/bottom, nudge seams, save the PNG to Photos, or share PNG/PDF.

## Manual Screenshot Pipeline

1. The user imports overlapping screenshots from Photos in top-to-bottom order.
2. The app normalizes image orientation.
3. `VerticalStitcher` searches for the best vertical overlap between adjacent images.
4. `StitchPlan` renders the long screenshot and supports the same review/export path as recordings.

## Review And Export

Review state lives in `StitchWorkspace`, which owns the selected media, current `StitchPlan`, rendered result image, crop values, seam adjustments, and processing state. Saving uses Photos APIs for PNG output. Sharing uses temporary files for PNG and `PDFLongImageExporter` for PDF output.

## iOS Boundary

The app does not use private APIs, background capture, or accessibility-style app control. Public iOS APIs do not let one App Store app programmatically scroll or capture another app. Users control scrolling themselves through iOS Screen Recording or manual screenshots, then explicitly import the media into ScrollStitch.

## Design Principles

- Keep all media processing local.
- Prefer simple SwiftUI state and native controls.
- Keep algorithmic code in `ScrollStitchCore` so it is testable without UI.
- Avoid committing generated Xcode project files; `project.yml` is the source of truth.
