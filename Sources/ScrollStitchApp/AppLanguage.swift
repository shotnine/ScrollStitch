import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    static let storageKey = "appLanguage"
    static let defaultLanguage: AppLanguage = .english

    init(storedValue: String?) {
        self = AppLanguage(rawValue: storedValue ?? "") ?? .defaultLanguage
    }

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .simplifiedChinese: "中文"
        case .english: "English"
        }
    }
}

struct AppStrings {
    let language: AppLanguage

    var appTitle: String { text("ScrollStitch", "ScrollStitch") }
    var recordTabTitle: String { text("录屏", "Record") }
    var manualTabTitle: String { text("手动", "Manual") }
    var settingsTabTitle: String { text("设置", "Settings") }
    var languageSectionTitle: String { text("语言", "Language") }
    var languagePickerTitle: String { text("界面语言", "Interface Language") }
    var captureBoundaryTitle: String { text("系统限制", "iOS Boundary") }
    var captureBoundaryMessage: String {
        text(
            "iOS 不允许第三方 App 自动滚动或直接截取其他 App 的屏幕。请用系统录屏记录任意界面，手动滚动到结尾后导入本 App 自动拼接。",
            "iOS does not allow third-party apps to auto-scroll or directly capture other apps. Use system Screen Recording, scroll manually to the end, then import the video here for automatic stitching."
        )
    }

    var recordHeadline: String { text("录一次，自动拼成长截图。", "Record once. Stitch automatically.") }
    var recordSubtitle: String {
        text(
            "使用 iOS 系统录屏，平稳滚动页面，然后在这里选择录屏视频。",
            "Use iOS Screen Recording, scroll the page steadily, then choose the recording here."
        )
    }
    var recordTipStart: String { text("从内容稍上方开始", "Start slightly above the content") }
    var recordTipSteady: String { text("保持稳定速度滚动", "Scroll at a steady speed") }
    var recordTipStop: String { text("最后一行可见后再停止录制", "Stop after the final row is visible") }
    var chooseRecordingButton: String { text("选择录屏", "Choose Recording") }
    var generateLongScreenshotButton: String { text("生成长截图", "Generate Long Screenshot") }

    var sourcePickerTitle: String { text("来源", "Source") }
    var sourceModeAccessibilityLabel: String { text("来源模式", "Source mode") }
    var chooseScreenshotsButton: String { text("选择截图", "Choose Screenshots") }
    var chooseScreenRecordingButton: String { text("选择屏幕录制", "Choose Screen Recording") }
    var previewTitle: String { text("预览", "Preview") }
    var noLongScreenshotTitle: String { text("还没有长截图", "No Long Screenshot Yet") }
    var noLongScreenshotDescription: String {
        text(
            "导入截图或滚动录屏后，点击拼接。",
            "Import screenshots or a scrolling screen recording, then tap Stitch."
        )
    }
    var stitchButton: String { text("拼接", "Stitch") }
    var saveToPhotosAccessibilityLabel: String { text("保存到照片", "Save to Photos") }
    var shareAccessibilityLabel: String { text("分享", "Share") }

    var reviewTitle: String { text("微调", "Review") }
    var saveButton: String { text("保存", "Save") }
    var noResultTitle: String { text("没有结果", "No Result") }
    var noResultDescription: String { text("生成长截图后在这里微调。", "Generate a long screenshot to review it here.") }
    var topCropTitle: String { text("顶部裁剪", "Top crop") }
    var bottomCropTitle: String { text("底部裁剪", "Bottom crop") }
    var seamUpButton: String { text("上移", "Up") }
    var seamDownButton: String { text("下移", "Down") }
    var sharePNGAccessibilityLabel: String { text("分享 PNG", "Share PNG") }
    var sharePDFAccessibilityLabel: String { text("分享 PDF", "Share PDF") }

    var screenshotStitchingSection: String { text("截图拼接", "Screenshot Stitching") }
    var minimumOverlapTitle: String { text("最小重叠", "Minimum overlap") }
    var maximumOverlapTitle: String { text("最大重叠", "Maximum overlap") }
    var matchToleranceTitle: String { text("匹配容差", "Match tolerance") }
    var recordingFramesSection: String { text("录屏帧", "Recording Frames") }
    var frameIntervalTitle: String { text("抽帧间隔", "Frame interval") }
    var maximumFramesTitle: String { text("最大帧数", "Maximum frames") }
    var duplicateThresholdTitle: String { text("重复阈值", "Duplicate threshold") }
    var doneButton: String { text("完成", "Done") }

    func importModeTitle(_ mode: StitchWorkspace.ImportMode) -> String {
        switch mode {
        case .screenshots: text("截图", "Screenshots")
        case .recording: text("录屏", "Recording")
        }
    }

    func importTitle(for mode: StitchWorkspace.ImportMode) -> String {
        switch mode {
        case .screenshots: text("导入重叠截图", "Import overlapping screenshots")
        case .recording: text("导入滚动录屏", "Import a scrolling screen recording")
        }
    }

    func importSubtitle(for mode: StitchWorkspace.ImportMode) -> String {
        switch mode {
        case .screenshots:
            text(
                "按从上到下的顺序选择截图，App 会在本地移除重复重叠区域。",
                "Select screenshots in top-to-bottom order. The app removes repeated overlap locally."
            )
        case .recording:
            text(
                "用 iOS 系统录屏记录滚动内容，然后从照片中选择视频。",
                "Record scrolling content with iOS Screen Recording, then choose the video from Photos."
            )
        }
    }

    func processingMessage(_ state: StitchWorkspace.ProcessingState) -> String {
        switch state {
        case .idle: text("就绪", "Ready")
        case .loading(let status): statusMessage(status)
        case .stitching: text("正在生成长截图...", "Building long screenshot...")
        case .saving: text("正在保存到照片...", "Saving to Photos...")
        case .success(let status), .failure(let status): statusMessage(status)
        }
    }

    func selectedScreenshotsAccessibilityLabel(_ count: Int) -> String {
        text("已选择 \(count) 张截图", "\(count) selected screenshots")
    }

    func seamLabel(index: Int, count: Int) -> String {
        text("接缝 \(index) / \(count)", "Seam \(index) of \(count)")
    }

    private func statusMessage(_ status: StitchWorkspace.StatusMessage) -> String {
        switch status {
        case .loadingScreenshots(let count):
            text("正在载入 \(count) 张截图...", "Loading \(count) screenshots...")
        case .loadedScreenshots(let count):
            text("已载入 \(count) 张截图", "Loaded \(count) screenshots")
        case .chooseAtLeastTwoScreenshots:
            text("请至少选择两张截图", "Choose at least two screenshots")
        case .loadingRecording:
            text("正在载入录屏...", "Loading recording...")
        case .couldNotLoadRecording:
            text("无法载入所选录屏", "Could not load the selected recording")
        case .recordingReady:
            text("录屏已就绪", "Recording ready")
        case .chooseRecordingFirst:
            text("请先选择一个屏幕录制", "Choose a screen recording first")
        case .longScreenshotReady:
            text("长截图已生成", "Long screenshot is ready")
        case .readyWithGaps(let pairs):
            text(
                "长截图已生成，但第 \(pairs.map { "\($0 + 1)–\($0 + 2)" }.joined(separator: "、")) 张之间没有找到重叠，已直接拼接",
                "Done, but no overlap was found between screenshots \(pairs.map { "\($0 + 1)–\($0 + 2)" }.joined(separator: ", ")); they were joined end to end. Check their order."
            )
        case .savedToPhotos(let width, let height):
            text("已保存到照片（PNG，\(width) × \(height)）", "Saved to Photos (PNG, \(width) × \(height) px)")
        case .custom(let message):
            message
        }
    }

    private func text(_ simplifiedChinese: String, _ english: String) -> String {
        switch language {
        case .simplifiedChinese: simplifiedChinese
        case .english: english
        }
    }
}
