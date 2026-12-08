import PhotosUI
import SwiftUI

struct ContentView: View {
    @StateObject private var workspace = StitchWorkspace()
    @AppStorage(AppLanguage.storageKey) private var storedLanguageRawValue = AppLanguage.defaultLanguage.rawValue

    private var language: AppLanguage {
        AppLanguage(storedValue: storedLanguageRawValue)
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { language },
            set: { storedLanguageRawValue = $0.rawValue }
        )
    }

    private var strings: AppStrings {
        AppStrings(language: language)
    }

    var body: some View {
        TabView {
            RecordHomeView(workspace: workspace, strings: strings)
                .tabItem {
                    Label(strings.recordTabTitle, systemImage: "record.circle")
                }

            ManualStitchView(workspace: workspace, strings: strings, language: languageBinding)
                .tabItem {
                    Label(strings.manualTabTitle, systemImage: "photo.stack")
                }

            SettingsView(workspace: workspace, strings: strings, language: languageBinding)
                .tabItem {
                    Label(strings.settingsTabTitle, systemImage: "slider.horizontal.3")
                }
        }
        .environment(\.locale, Locale(identifier: language.rawValue))
    }
}

private struct ManualStitchView: View {
    @ObservedObject var workspace: StitchWorkspace
    let strings: AppStrings
    @Binding var language: AppLanguage
    @State private var imageItems: [PhotosPickerItem] = []
    @State private var videoItem: PhotosPickerItem?
    @State private var isShowingSettings = false
    @State private var shareFile: ShareFile?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    modePicker
                    importPanel
                    previewPanel
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(strings.appTitle)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .accessibilityLabel(strings.settingsTabTitle)
                }
            }
            .safeAreaInset(edge: .bottom) {
                actionBar
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView(workspace: workspace, strings: strings, language: $language)
            }
            .sheet(item: $shareFile) { file in
                ShareSheet(items: [file.url])
            }
            .onChange(of: imageItems) { _, newValue in
                Task { await workspace.loadImages(from: newValue) }
            }
            .onChange(of: videoItem) { _, newValue in
                Task { await workspace.loadVideo(from: newValue) }
            }
            .onAppear {
                workspace.mode = .screenshots
            }
        }
    }

    private var modePicker: some View {
        Picker(strings.sourcePickerTitle, selection: $workspace.mode) {
            ForEach(StitchWorkspace.ImportMode.allCases) { mode in
                Text(strings.importModeTitle(mode)).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel(strings.sourceModeAccessibilityLabel)
    }

    private var importPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(strings.importTitle(for: workspace.mode), systemImage: workspace.mode.symbolName)
                .font(.headline)

            Text(strings.importSubtitle(for: workspace.mode))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if workspace.mode == .screenshots {
                PhotosPicker(selection: $imageItems, maxSelectionCount: 100, selectionBehavior: .ordered, matching: .images) {
                    Label(strings.chooseScreenshotsButton, systemImage: "photo.on.rectangle.angled")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                SelectedImageStrip(images: workspace.selectedImages, strings: strings)
            } else {
                PhotosPicker(selection: $videoItem, matching: .videos) {
                    Label(strings.chooseScreenRecordingButton, systemImage: "record.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                if let selectedVideoName = workspace.selectedVideoName {
                    Label(selectedVideoName, systemImage: "film")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if workspace.state.isBusy {
                ProgressView(strings.processingMessage(workspace.state))
            } else {
                Label(strings.processingMessage(workspace.state), systemImage: workspace.state.symbolName)
                    .font(.footnote)
                    .foregroundStyle(workspace.state.tint)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var previewPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(strings.previewTitle, systemImage: "doc.viewfinder")
                .font(.headline)

            if let resultImage = workspace.resultImage {
                ResultPreview(image: resultImage)
            } else {
                ContentUnavailableView(
                    strings.noLongScreenshotTitle,
                    systemImage: "rectangle.stack",
                    description: Text(strings.noLongScreenshotDescription)
                )
                .frame(minHeight: 260)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button {
                Task { await workspace.stitch() }
            } label: {
                Label(strings.stitchButton, systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!workspace.canStitch || workspace.state.isBusy)

            Button {
                Task { await workspace.saveResult() }
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .frame(width: 42, height: 32)
            }
            .buttonStyle(.bordered)
            .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            .accessibilityLabel(strings.saveToPhotosAccessibilityLabel)

            Button {
                Task { shareFile = await workspace.exportResultForSharing() }
            } label: {
                Text("PNG").frame(height: 32)
            }
            .buttonStyle(.bordered)
            .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            .accessibilityLabel(strings.sharePNGAccessibilityLabel)

            Button {
                Task { shareFile = await workspace.exportResultAsPDFForSharing() }
            } label: {
                Text("PDF").frame(height: 32)
            }
            .buttonStyle(.bordered)
            .disabled(workspace.resultImage == nil || workspace.state.isBusy)
            .accessibilityLabel(strings.sharePDFAccessibilityLabel)
        }
        .padding()
        .background(.bar)
    }
}

private struct SelectedImageStrip: View {
    let images: [UIImage]
    let strings: AppStrings

    var body: some View {
        if images.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, image in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 64, height: 104)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay(alignment: .topLeading) {
                                Text("\(index + 1)")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(.thinMaterial, in: Capsule())
                                    .padding(5)
                            }
                    }
                }
            }
            .accessibilityLabel(strings.selectedScreenshotsAccessibilityLabel(images.count))
        }
    }
}

#Preview {
    ContentView()
}
