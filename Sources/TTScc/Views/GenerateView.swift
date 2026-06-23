import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct GenerateView: View {
    @Bindable var store: TaskStore
    @State private var showAdvanced = false

    private var canStart: Bool {
        !isRunning
            && !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !store.generationSettings.outputPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var isRunning: Bool {
        store.phase == .generatingSegments || store.phase == .concatenating
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("生成音频")
                        .font(.title2.weight(.semibold))
                    Text("\(validSegmentCount) 个非空分段可生成")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    pathField(
                        title: "Voice",
                        text: $store.generationSettings.voicePath,
                        buttonTitle: "Choose",
                        systemImage: "waveform"
                    ) {
                        chooseVoice()
                    }

                    pathField(
                        title: "Output WAV",
                        text: $store.generationSettings.outputPath,
                        buttonTitle: "Save As",
                        systemImage: "square.and.arrow.down"
                    ) {
                        chooseOutput()
                    }

                    pathField(
                        title: "Model Directory",
                        text: $store.generationSettings.modelDirectory,
                        buttonTitle: "Choose",
                        systemImage: "folder"
                    ) {
                        chooseModelDirectory()
                    }

                    Picker("Device", selection: $store.generationSettings.device) {
                        Text("mps").tag("mps")
                        Text("cpu").tag("cpu")
                        Text("cuda").tag("cuda")
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                }

                DisclosureGroup("Advanced Parameters", isExpanded: $showAdvanced) {
                    AdvancedGenerationSettingsView(settings: $store.generationSettings)
                        .padding(.top, 10)
                }

                HStack {
                    Button {
                        store.selectedStep = .edit
                        store.saveRecentTask()
                    } label: {
                        Label("上一步", systemImage: "arrow.left")
                    }
                    .disabled(isRunning)

                    Button {
                        store.startGeneration()
                    } label: {
                        Label("开始生成", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canStart)

                    Button(role: .cancel) {
                        store.cancelGeneration()
                    } label: {
                        Label("取消", systemImage: "stop.fill")
                    }
                    .disabled(!isRunning)

                    Spacer()
                }

                GenerationProgressView(store: store)
            }
            .padding(24)
        }
        .onChange(of: store.generationSettings) {
            store.saveRecentTask()
        }
    }

    private var validSegmentCount: Int {
        store.segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    private func pathField(
        title: String,
        text: Binding<String>,
        buttonTitle: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .frame(width: 120, alignment: .leading)
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
            Button(action: action) {
                Label(buttonTitle, systemImage: systemImage)
            }
        }
    }

    private func chooseVoice() {
        guard let url = FilePanel.openFile(allowedContentTypes: [.audio, .wav]) else { return }
        store.generationSettings.voicePath = url.path
        store.saveRecentTask()
    }

    private func chooseOutput() {
        guard let url = FilePanel.saveWAV(defaultName: "ttscc-output.wav") else { return }
        store.generationSettings.outputPath = url.path
        store.saveRecentTask()
    }

    private func chooseModelDirectory() {
        guard let url = FilePanel.openDirectory() else { return }
        store.generationSettings.modelDirectory = url.path
        store.saveRecentTask()
    }
}

private struct AdvancedGenerationSettingsView: View {
    @Binding var settings: GenerationSettings

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 10) {
            optionalDoubleRow("Temperature", value: $settings.temperature)
            optionalDoubleRow("Top-p", value: $settings.topP)
            optionalIntRow("Top-k", value: $settings.topK)
            optionalIntRow("Num beams", value: $settings.numBeams)
            optionalDoubleRow("Repetition penalty", value: $settings.repetitionPenalty)
            optionalDoubleRow("Length penalty", value: $settings.lengthPenalty)
            optionalIntRow("Max mel tokens", value: $settings.maxMelTokens)
            optionalStringRow("Emotion audio", value: $settings.emotionAudio)
            optionalStringRow("Emotion text", value: $settings.emotionText)
            optionalStringRow("Emotion vector", value: $settings.emotionVector)
            optionalDoubleRow("Emotion weight", value: $settings.emotionWeight)
        }
    }

    private func optionalDoubleRow(_ title: String, value: Binding<Double?>) -> some View {
        GridRow {
            Text(title)
            TextField(title, value: value, format: .number)
                .textFieldStyle(.roundedBorder)
                .frame(width: 160)
        }
    }

    private func optionalIntRow(_ title: String, value: Binding<Int?>) -> some View {
        GridRow {
            Text(title)
            TextField(title, value: value, format: .number)
                .textFieldStyle(.roundedBorder)
                .frame(width: 160)
        }
    }

    private func optionalStringRow(_ title: String, value: Binding<String?>) -> some View {
        GridRow {
            Text(title)
            TextField(title, text: Binding(
                get: { value.wrappedValue ?? "" },
                set: { value.wrappedValue = $0.isEmpty ? nil : $0 }
            ))
            .textFieldStyle(.roundedBorder)
            .frame(minWidth: 300)
        }
    }
}

private enum FilePanel {
    static func openFile(allowedContentTypes: [UTType]) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = allowedContentTypes
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func openDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func saveWAV(defaultName: String) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = defaultName
        panel.allowedContentTypes = [.wav]
        return panel.runModal() == .OK ? panel.url : nil
    }
}
