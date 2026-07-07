import PhotosUI
import SwiftUI

struct RecordHomeView: View {
    @ObservedObject var workspace: StitchWorkspace
    let strings: AppStrings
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
            .navigationTitle(strings.appTitle)
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .navigationDestination(isPresented: $isShowingReview) {
                StitchReviewView(workspace: workspace, strings: strings)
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
            Label(strings.recordHeadline, systemImage: "record.circle")
                .font(.title2.weight(.semibold))
            Text(strings.recordSubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var tipsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(strings.recordTipStart, systemImage: "1.circle")
            Label(strings.recordTipSteady, systemImage: "2.circle")
            Label(strings.recordTipStop, systemImage: "3.circle")
        }
        .font(.subheadline)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var recordingPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            PhotosPicker(selection: $videoItem, matching: .videos) {
                Label(strings.chooseRecordingButton, systemImage: "film.stack")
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
            ProgressView(strings.processingMessage(workspace.state))
        } else {
            Label(strings.processingMessage(workspace.state), systemImage: workspace.state.symbolName)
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
            Label(strings.generateLongScreenshotButton, systemImage: "wand.and.stars")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(workspace.selectedVideoURL == nil || workspace.state.isBusy)
        .padding()
        .background(.bar)
    }
}

#Preview {
    RecordHomeView(workspace: StitchWorkspace(), strings: AppStrings(language: .simplifiedChinese))
}
