import SwiftUI

struct StitchReviewView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ObservedObject var workspace: StitchWorkspace
    let strings: AppStrings
    @State private var shareFile: ShareFile?
    @State private var selectedSeamIndex = 0

    var body: some View {
        reviewContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
            .background(Color(.systemGroupedBackground))
        .navigationTitle(strings.reviewTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(strings.saveButton) {
                    Task { await workspace.saveResult() }
                }
                .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            }
        }
        .sheet(item: $shareFile) { file in
            ShareSheet(items: [file.url])
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tools
        }
        .onAppear {
            clampSelectedSeamIndex(to: workspace.stitchPlan?.seams.count ?? 0)
        }
        .onChange(of: workspace.stitchPlan?.seams.count ?? 0) { _, count in
            clampSelectedSeamIndex(to: count)
        }
    }

    @ViewBuilder
    private var reviewContent: some View {
        if let image = workspace.resultImage {
            ResultPreview(image: image, minHeight: previewMinHeight)
        } else {
            ContentUnavailableView(
                strings.noResultTitle,
                systemImage: "doc.viewfinder",
                description: Text(strings.noResultDescription)
            )
            .frame(minHeight: previewMinHeight)
        }
    }

    private var tools: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                cropControls
                seamControls
                exportControls
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: toolsMaxHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    private var previewMinHeight: CGFloat {
        verticalSizeClass == .compact ? 120 : 260
    }

    private var toolsMaxHeight: CGFloat {
        verticalSizeClass == .compact ? 180 : 320
    }

    private var cropControls: some View {
        VStack(spacing: 8) {
            ReviewSliderRow(
                title: strings.topCropTitle,
                value: $workspace.topCrop,
                range: 0...1200,
                step: 1,
                unit: "pt"
            ) {
                workspace.updateCrop(top: workspace.topCrop, bottom: workspace.bottomCrop)
            }

            ReviewSliderRow(
                title: strings.bottomCropTitle,
                value: $workspace.bottomCrop,
                range: 0...1200,
                step: 1,
                unit: "pt"
            ) {
                workspace.updateCrop(top: workspace.topCrop, bottom: workspace.bottomCrop)
            }
        }
        .disabled(workspace.resultImage == nil || workspace.state.isBusy)
    }

    @ViewBuilder
    private var seamControls: some View {
        if let seams = workspace.stitchPlan?.seams, !seams.isEmpty {
            let maxIndex = seams.count - 1
            let selectedIndex = min(selectedSeamIndex, maxIndex)
            let selectedSeam = seams[selectedIndex]

            VStack(alignment: .leading, spacing: 8) {
                Stepper(
                    value: Binding(
                        get: { min(selectedSeamIndex, maxIndex) },
                        set: { selectedSeamIndex = min(max($0, 0), maxIndex) }
                    ),
                    in: 0...maxIndex
                ) {
                    Text(strings.seamLabel(index: selectedIndex + 1, count: seams.count))
                        .font(.footnote)
                }

                HStack(spacing: 10) {
                    Button {
                        workspace.adjustSeam(pairIndex: selectedSeam.pairIndex, delta: -1)
                    } label: {
                        Label(strings.seamUpButton, systemImage: "arrow.up")
                            .frame(maxWidth: .infinity)
                    }

                    Button {
                        workspace.adjustSeam(pairIndex: selectedSeam.pairIndex, delta: 1)
                    } label: {
                        Label(strings.seamDownButton, systemImage: "arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.bordered)
                .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            }
        }
    }

    private var exportControls: some View {
        HStack(spacing: 10) {
            Button {
                Task { await workspace.saveResult() }
            } label: {
                Label(strings.saveButton, systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                shareFile = workspace.exportResultForSharing()
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .frame(width: 44, height: 34)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(strings.sharePNGAccessibilityLabel)

            Button {
                shareFile = workspace.exportResultAsPDFForSharing()
            } label: {
                Image(systemName: "doc.richtext")
                    .frame(width: 44, height: 34)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(strings.sharePDFAccessibilityLabel)
        }
        .disabled(workspace.resultImage == nil || workspace.state.isBusy)
    }

    private func clampSelectedSeamIndex(to count: Int) {
        guard count > 0 else {
            selectedSeamIndex = 0
            return
        }

        selectedSeamIndex = min(max(selectedSeamIndex, 0), count - 1)
    }
}

private struct ReviewSliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.rounded()))\(unit)")
                    .foregroundStyle(.secondary)
            }

            Slider(value: $value, in: range, step: step)
                .onChange(of: value) { _, _ in
                    onChange()
                }
        }
        .font(.footnote)
    }
}

#Preview {
    NavigationStack {
        StitchReviewView(workspace: StitchWorkspace(), strings: AppStrings(language: .simplifiedChinese))
    }
}
