import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct GenerateView: View {
    @Bindable var store: TaskStore
    @State private var showAdvanced = false
    @State private var showVoiceLibrary = false
    @State private var voiceLibraryStartsWithEditor = false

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

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("音色与输出", detail: "选择克隆音频，保存为常用音色后可在下次生成时直接复用。")

                    voicePresetControls

                    Divider()

                    pathField(
                        title: "输出文件",
                        text: $store.generationSettings.outputPath,
                        buttonTitle: "另存为",
                        systemImage: "square.and.arrow.down"
                    ) {
                        chooseOutput()
                    }
                }
                .padding(16)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("生成设置", detail: "常用参数放在这里，高级参数保持折叠。")

                    pathField(
                        title: "模型目录",
                        text: $store.generationSettings.modelDirectory,
                        buttonTitle: "选择",
                        systemImage: "folder"
                    ) {
                        chooseModelDirectory()
                    }

                    generationParameterRow

                    DisclosureGroup("高级参数", isExpanded: $showAdvanced) {
                        AdvancedGenerationSettingsView(settings: $store.generationSettings)
                            .padding(.top, 10)
                    }
                }
                .padding(16)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                }

                GenerationProgressView(store: store)

                HStack(spacing: 10) {
                    Spacer()

                    Button {
                        store.selectedStep = .edit
                        store.saveCurrentProject()
                    } label: { Text("上一步") }
                    .disabled(isRunning)

                    Button(role: .cancel) {
                        store.cancelGeneration()
                    } label: { Text("取消") }
                    .disabled(!isRunning)

                    Button {
                        store.startGeneration()
                    } label: { Text("开始生成") }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canStart)
                }
            }
            .padding(24)
        }
        .onChange(of: store.generationSettings) {
            store.saveCurrentProject()
        }
        .onChange(of: store.splitSettings) {
            store.saveCurrentProject()
        }
        .onAppear {
            store.refreshVoicePresets()
        }
        .sheet(isPresented: $showVoiceLibrary) {
            VoiceLibrarySheet(store: store, startsWithEditor: voiceLibraryStartsWithEditor)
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

    private func sectionHeader(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var voicePresetControls: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("当前音色")
                .frame(width: 120, alignment: .leading)

            HStack(spacing: 10) {
                Image(systemName: currentVoicePreset == nil ? "waveform.circle" : "checkmark.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(currentVoicePreset == nil ? Color.secondary : Color.green)

                VStack(alignment: .leading, spacing: 2) {
                    Text(currentVoiceTitle)
                        .font(.headline)
                    Text(currentVoiceDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()
            }
            .padding(12)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.secondary.opacity(0.14), lineWidth: 1)
            }

            Button {
                voiceLibraryStartsWithEditor = false
                showVoiceLibrary = true
            } label: {
                Label("选择音色", systemImage: "rectangle.grid.2x2")
            }

            Button {
                voiceLibraryStartsWithEditor = true
                showVoiceLibrary = true
            } label: {
                Label("新建音色", systemImage: "plus")
            }
        }
    }

    private var generationParameterRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 22) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("运算设备")
                    .frame(width: 120, alignment: .leading)
                Picker("运算设备", selection: $store.generationSettings.device) {
                    Text("MPS").tag("mps")
                    Text("CPU").tag("cpu")
                    Text("CUDA").tag("cuda")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 220)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("静音间隔")
                    .foregroundStyle(.secondary)
                Stepper(value: $store.splitSettings.silenceMilliseconds, in: 0...5000, step: 50) {
                    TextField("静音间隔", value: $store.splitSettings.silenceMilliseconds, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 92)
                }
                Text("毫秒")
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private var currentVoicePreset: VoicePreset? {
        store.voicePresets.first {
            $0.audioPath == store.generationSettings.voicePath
        }
    }

    private var currentVoiceTitle: String {
        if let currentVoicePreset {
            return currentVoicePreset.name
        }

        if !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "未入库音色"
        }

        return "未选择音色"
    }

    private var currentVoiceDetail: String {
        if let currentVoicePreset {
            return currentVoicePreset.fileName
        }

        if !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: store.generationSettings.voicePath).lastPathComponent
        }

        return "请从音色库选择，或新建一个音色"
    }

    private func chooseOutput() {
        guard let url = FilePanel.saveWAV(defaultName: "ttscc-output.wav") else { return }
        store.generationSettings.outputPath = url.path
        store.saveCurrentProject()
    }

    private func chooseModelDirectory() {
        guard let url = FilePanel.openDirectory() else { return }
        store.generationSettings.modelDirectory = url.path
        store.saveCurrentProject()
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
