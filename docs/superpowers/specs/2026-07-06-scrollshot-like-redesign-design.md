# ScrollStitch ScrollShot-Like Redesign

Date: 2026-07-06

## Goal

Rebuild ScrollStitch around the product model demonstrated by ScrollShot: the user records a scrolling screen once, then the app turns that recording into a clean long screenshot with review, adjustment, save, PDF export, and sharing.

The target behavior is not silent background capture or automatic control of another app. iOS public APIs do not allow a third-party app to programmatically scroll WeChat, Safari, Settings, or another app and capture its pixels without user action. The product must stay App Store-safe: the user records or selects source media, and ScrollStitch processes it locally.

## Reference Product

Reference URL: https://scrollshot.work/zh/

The reference product positions the workflow as:

- Record scrolling once.
- Automatically extract frames, remove duplicates, match overlap, and generate a long screenshot.
- Review and fine-tune seams before saving.
- Export images or PDFs.
- Keep manual screenshot stitching as a free fallback.
- Process media locally.

ScrollShot's FAQ says the user starts system screen recording, scrolls the page, stops recording, then chooses the video segment in the app. That makes the first implementation path clear: video import and local processing should be the primary workflow.

## Product Scope

### MVP

1. Record-guided home flow
   - First screen explains the three-step flow: record, import latest recording, auto stitch.
   - Primary action opens the video picker focused on screen recordings.
   - Secondary action opens manual screenshot stitching.
   - The app shows a short checklist for good results: start slightly above the content, scroll steadily, keep overlap, stop after the end.

2. Video-to-long-image pipeline
   - Import a selected screen recording from Photos.
   - Extract frames at a configurable cadence.
   - Score frame similarity to remove near-duplicates.
   - Detect vertical overlap between retained frames.
   - Stitch retained frames into one long image.
   - Surface clear failure states when overlap cannot be detected.

3. Review and micro-adjust
   - Show the generated long screenshot in a review screen.
   - Provide crop controls for top and bottom.
   - Provide seam review for each join.
   - Allow small per-seam vertical adjustments.
   - Allow hiding common right-edge scroll indicator artifacts with an optional crop/paint-safe mask.

4. Export
   - Save PNG to Photos.
   - Share PNG through the system share sheet.
   - Export a PDF version through the share sheet.

5. Manual stitching fallback
   - Keep the current multiple-screenshot import path.
   - Let users reorder screenshots before stitching.
   - Use the same review/export screen as video stitching.

### Post-MVP

1. ReplayKit Broadcast Extension
   - Add a broadcast upload extension as a more integrated screen-recording path.
   - Use an App Group container to pass captured frames or metadata to the main app.
   - Keep user consent explicit through iOS recording/broadcast UI.

2. Advanced editing
   - Markup, blur, watermark, and redaction tools.
   - Theme presets and language settings.
   - Batch cleanup of original source screenshots or recordings after export, with confirmation.

3. Pro-style packaging
   - Feature flags for manual versus automatic workflows.
   - In-app purchase can be considered later, but it is out of scope for the open-source implementation unless explicitly requested.

## Non-Goals

- Do not use private APIs.
- Do not attempt to control or auto-scroll other apps.
- Do not promise perfect stitching for dynamic content, carousels, video, animated ads, or fast scrolling.
- Do not upload screenshots or recordings to a server for stitching.
- Do not make the in-app web browser the primary workflow. It can remain as a secondary tool or be removed if it distracts from the product.

## User Experience

### App Structure

Use a native iPhone design with three tabs:

1. Record
   - Primary workflow for screen recordings.
   - Large primary button: "Choose Recording".
   - Small helper panel with recording tips.
   - Recent result card after processing.

2. Manual
   - Screenshot picker, selected image strip, reorder, stitch.
   - Good for free fallback and cases where a recording is not available.

3. Settings
   - Stitching tolerance.
   - Frame sampling interval.
   - Maximum frame count.
   - Export defaults.
   - Theme accent.

The current Web Capture tab should be removed from the primary navigation. If kept, it belongs under Settings or as a secondary "Web Page" utility because it only works for pages loaded inside ScrollStitch.

### Processing Flow

1. User selects a screen recording.
2. App analyzes the asset and shows a processing sheet:
   - Loading video.
   - Extracting frames.
   - Removing duplicate frames.
   - Matching overlaps.
   - Rendering long screenshot.
3. App opens Review.
4. User can adjust crop or seams.
5. User saves or shares image/PDF.

### Review Screen

Review should be a focused editor:

- Top bar: Back, title, Save.
- Canvas: scrollable long image preview.
- Bottom tools: Crop, Seams, Clean, Share.
- Seam mode shows join markers and lets users nudge the selected seam up or down by small increments.
- Crop mode shows top and bottom handles.
- Clean mode offers right-edge scroll indicator cleanup.

## Architecture

### Existing Code To Reuse

- `VideoFrameExtractor`: keep and extend for deterministic frame extraction.
- `VideoFrameSamplingPolicy`: keep and expand with duplicate filtering configuration.
- `VerticalStitcher`: keep the overlap matching core, but expose seam metadata in addition to the final image.
- `PhotoLibraryWriter`: keep for saving.
- `ShareSheet`: keep for export.
- `ResultPreview`: evolve into the review canvas.

### New Core Types

1. `RecordingImportSession`
   - Owns selected video state, progress, and errors.
   - Coordinates video analysis and result generation.

2. `FrameDeduplicator`
   - Accepts sampled frames.
   - Removes near-identical frames using perceptual or downsampled pixel differences.

3. `StitchPlan`
   - Stores retained frames, overlap heights, seam positions, and crop bounds.
   - Allows review edits without reprocessing the original video.

4. `AdjustableVerticalStitcher`
   - Builds on `VerticalStitcher`.
   - Returns both image and seam metadata.
   - Can re-render from a `StitchPlan` after user seam adjustments.

5. `PDFExporter`
   - Renders the final long image into one or more PDF pages.
   - Shares via temporary file URL.

### App Layer

1. `RecordHomeView`
   - Main entry point.
   - Video picker and recording instructions.

2. `RecordingProcessingView`
   - Progress UI for analysis.

3. `StitchReviewView`
   - Shared review/export editor for video and manual stitching.

4. `ManualStitchView`
   - Existing screenshot workflow, renamed and tightened.

5. `SettingsView`
   - Existing settings, expanded for export and cleanup preferences.

## Data Flow

```text
PhotosPicker video
  -> VideoFrameExtractor
  -> FrameDeduplicator
  -> AdjustableVerticalStitcher
  -> StitchPlan + rendered UIImage
  -> StitchReviewView
  -> PNG/PDF export
```

Manual screenshots use the same lower half of the flow:

```text
PhotosPicker images
  -> ordered frames
  -> AdjustableVerticalStitcher
  -> StitchPlan + rendered UIImage
  -> StitchReviewView
  -> PNG/PDF export
```

## Error Handling

- No video selected: return to Record home with an idle state.
- Video cannot be read: show a recoverable error and suggest choosing another recording.
- Too few useful frames: suggest scrolling slower or recording longer.
- Insufficient overlap: show manual mode or seam adjustment path.
- Very tall output: cap rendering size and offer PDF export or lower frame density.
- Photo save denied: keep result available and offer share sheet.

## Testing

### Unit Tests

- Frame deduplication keeps meaningful scroll changes and removes static duplicates.
- Stitch plan reports seam metadata.
- Manual seam adjustment changes output height predictably.
- PDF exporter creates a readable file URL.
- Error states map to user-facing messages.

### Integration Tests

- Synthetic scrolling video or generated frame sequence produces a long image.
- Manual screenshots still stitch successfully.
- Re-rendering after seam adjustment does not re-extract video frames.

### Manual Tests

- Record a long webpage and import it.
- Record a chat-style page and import it.
- Try fast scrolling and verify failure guidance.
- Save PNG to Photos.
- Share PDF.
- Verify all processing remains local.

## Implementation Notes

- Preserve the open-source structure and GitHub CI.
- Keep the app iPhone-first and SwiftUI-native.
- Avoid copying ScrollShot branding, name, icon, or paid feature packaging.
- Match the workflow model, not the proprietary visual identity.
- The first milestone should replace the current Web Capture-first home screen with the Record-first workflow while reusing the existing video extraction and stitching code.
