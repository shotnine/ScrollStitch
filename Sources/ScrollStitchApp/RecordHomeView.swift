import PhotosUI
import SwiftUI

struct RecordHomeView: View {
    @ObservedObject var workspace: StitchWorkspace
    @State private var videoItem: PhotosPickerItem?
    @State private var isShowingReview = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    tipsPanel
                    recordingPicker
                    processingStatus
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("ScrollStitch")
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .navigationDestination(isPresented: $isShowingReview) {
                RecordReviewFallbackView(workspace: workspace)
            }
            .onChange(of: videoItem) { _, newValue in
                Task {
                    workspace.mode = .recording
                    await workspace.loadVideo(from: newValue)
                }
            }
            .onChange(of: workspace.resultImage != nil) { _, hasResult in
                isShowingReview = hasResult
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Record once. Stitch automatically.", systemImage: "record.circle")
                .font(.title2.weight(.semibold))
            Text("Use iOS Screen Recording, scroll the page steadily, then choose the recording here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var tipsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Start slightly above the content", systemImage: "1.circle")
            Label("Scroll at a steady speed", systemImage: "2.circle")
            Label("Stop after the final row is visible", systemImage: "3.circle")
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var recordingPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            PhotosPicker(selection: $videoItem, matching: .videos) {
                Label("Choose Recording", systemImage: "film.stack")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            if let selectedVideoName = workspace.selectedVideoName {
                Label(selectedVideoName, systemImage: "film")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var processingStatus: some View {
        if workspace.state.isBusy {
            ProgressView(workspace.state.message)
        } else {
            Label(workspace.state.message, systemImage: workspace.state.symbolName)
                .font(.footnote)
                .foregroundStyle(workspace.state.tint)
        }
    }

    private var bottomBar: some View {
        Button {
            Task {
                workspace.mode = .recording
                await workspace.stitch()
            }
        } label: {
            Label("Generate Long Screenshot", systemImage: "wand.and.stars")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(workspace.selectedVideoURL == nil || workspace.state.isBusy)
        .padding()
        .background(.bar)
    }
}

private struct RecordReviewFallbackView: View {
    @ObservedObject var workspace: StitchWorkspace

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let image = workspace.resultImage {
                    ResultPreview(image: image)
                } else {
                    ContentUnavailableView(
                        "No Long Screenshot Yet",
                        systemImage: "rectangle.stack",
                        description: Text("Generate a long screenshot to preview it here.")
                    )
                    .frame(minHeight: 260)
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Review")
    }
}

#Preview {
    RecordHomeView(workspace: StitchWorkspace())
}
