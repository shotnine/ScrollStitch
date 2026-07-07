import SwiftUI

struct SettingsView: View {
    @ObservedObject var workspace: StitchWorkspace
    let strings: AppStrings
    @Binding var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section(strings.languageSectionTitle) {
                    Picker(strings.languagePickerTitle, selection: $language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(strings.captureBoundaryTitle) {
                    Text(strings.captureBoundaryMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section(strings.screenshotStitchingSection) {
                    SliderRow(
                        title: strings.minimumOverlapTitle,
                        value: $workspace.minimumOverlap,
                        range: 8...160,
                        step: 1,
                        unit: "px"
                    )
                    SliderRow(
                        title: strings.maximumOverlapTitle,
                        value: $workspace.maximumOverlap,
                        range: 120...900,
                        step: 10,
                        unit: "px"
                    )
                    SliderRow(
                        title: strings.matchToleranceTitle,
                        value: $workspace.mismatchThreshold,
                        range: 2...40,
                        step: 1,
                        unit: ""
                    )
                }

                Section(strings.recordingFramesSection) {
                    SliderRow(
                        title: strings.frameIntervalTitle,
                        value: $workspace.frameInterval,
                        range: 0.25...1.2,
                        step: 0.05,
                        unit: "s"
                    )
                    SliderRow(
                        title: strings.maximumFramesTitle,
                        value: $workspace.maximumFrameCount,
                        range: 12...120,
                        step: 1,
                        unit: ""
                    )
                    SliderRow(
                        title: strings.duplicateThresholdTitle,
                        value: $workspace.deduplicationThreshold,
                        range: 0...20,
                        step: 1,
                        unit: ""
                    )
                }
            }
            .navigationTitle(strings.settingsTabTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(strings.doneButton) {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                Spacer()
                Text(formattedValue)
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range, step: step)
        }
    }

    private var formattedValue: String {
        if unit == "s" {
            return String(format: "%.2f%@", value, unit)
        }
        return "\(Int(value.rounded()))\(unit)"
    }
}
