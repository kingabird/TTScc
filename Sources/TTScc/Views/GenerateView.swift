import AppKit
import SwiftUI

private enum GenerationParameterTab: String, CaseIterable, Identifiable {
    case common
    case advanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .common:
            "常用"
        case .advanced:
            "高级"
        }
    }
}

extension NSSound: PlayableAudio {
    func playAudio() {
        play()
    }

    func stopAudio() {
        stop()
    }
}

struct GenerateView: View {
    @Bindable var store: TaskStore
    @State private var selectedParameterTab: GenerationParameterTab = .common
    @State private var showVoiceLibrary = false
    @State private var voiceLibraryStartsWithEditor = false
    @State private var pendingDeleteAudio: GeneratedAudio?
    @State private var actionError: String?

    private var canStart: Bool {
        !isRunning
            && !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var isRunning: Bool {
        store.phase == .generatingSegments || store.phase == .concatenating
    }

    private var canConcatenate: Bool {
        !isRunning && store.generatedAudios.contains {
            $0.isSelected && $0.status == .completed && $0.audioPath != nil
        }
    }

    private var hasGeneratedAudios: Bool {
        !store.generatedAudios.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                generationSettingsModule

                GenerationProgressView(store: store, showsDiagnosticLogs: false)

                if !store.generatedAudios.isEmpty {
                    GeneratedAudioReviewView(
                        store: store,
                        pendingDeleteAudio: $pendingDeleteAudio,
                        actionError: $actionError
                    )
                }

                if let actionError {
                    Label(actionError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }

                DiagnosticLogView(store: store)

                footerActions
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
        .confirmationDialog(
            "删除分段音频？",
            isPresented: Binding(
                get: { pendingDeleteAudio != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingDeleteAudio = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("删除文本和音频", role: .destructive) {
                if let audio = pendingDeleteAudio {
                    deleteGeneratedAudio(audio)
                }
                pendingDeleteAudio = nil
            }
            Button("取消", role: .cancel) {
                pendingDeleteAudio = nil
            }
        } message: {
            Text("这会从项目中删除该分段文本和已生成音频。若只是不想参与合成，请取消勾选。")
        }
    }

    private var validSegmentCount: Int {
        store.segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }

    private var footerActions: some View {
        HStack(spacing: 10) {
            Spacer()

            if isRunning {
                Button(role: .cancel) {
                    store.cancelGeneration()
                } label: {
                    Label("取消", systemImage: "stop.circle")
                }
            } else {
                Button {
                    store.selectedStep = .edit
                    store.saveCurrentProject()
                } label: {
                    Label("上一步", systemImage: "chevron.left")
                }

                switch store.phase {
                case .awaitingConcat:
                    Button {
                        store.startConcatenation()
                    } label: {
                        Label("合成所选", systemImage: "waveform.path")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canConcatenate)
                case .completed:
                    Button {
                        exportFinalAudio()
                    } label: {
                        Label("导出合成音频", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.finalOutputPath == nil)
                default:
                    if !hasGeneratedAudios {
                        Button {
                            store.startGeneration()
                        } label: {
                            Label("开始生成", systemImage: "waveform")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canStart)
                    }
                }
            }
        }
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

    private var generationSettingsModule: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("生成参数")
                    .font(.headline)

                Spacer()

                Button {
                    store.resetGenerationParameters()
                } label: {
                    Label("重置参数", systemImage: "arrow.counterclockwise")
                }
            }

            HStack {
                Picker("参数标签", selection: $selectedParameterTab) {
                    ForEach(GenerationParameterTab.allCases) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 240)

                Spacer()
            }

            switch selectedParameterTab {
            case .common:
                commonGenerationSettings
            case .advanced:
                AdvancedGenerationSettingsView(settings: $store.generationSettings)
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        }
    }

    private var commonGenerationSettings: some View {
        HStack(alignment: .top, spacing: 22) {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 10) {
                BoundedIntParameterRow(
                    title: "段间静音",
                    value: $store.splitSettings.silenceMilliseconds,
                    range: 0...5000,
                    step: 50,
                    suffix: "毫秒"
                )
                BoundedDoubleParameterRow(
                    title: "Temperature",
                    value: $store.generationSettings.temperature,
                    range: 0.1...2.0,
                    step: 0.1,
                    fractionDigits: 1
                )
                BoundedDoubleParameterRow(
                    title: "Top-p",
                    value: $store.generationSettings.topP,
                    range: 0.1...1.0,
                    step: 0.05,
                    fractionDigits: 2
                )
                BoundedIntParameterRow(
                    title: "Top-k",
                    value: $store.generationSettings.topK,
                    range: 1...100,
                    step: 1
                )
                BoundedDoubleParameterRow(
                    title: "Repetition penalty",
                    value: $store.generationSettings.repetitionPenalty,
                    range: 1.0...20.0,
                    step: 0.5,
                    fractionDigits: 1
                )
            }

            Spacer(minLength: 12)

            voicePresetPanel
                .frame(width: 320)
        }
    }

    private var voicePresetPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: currentVoicePreset == nil ? "waveform.circle" : "checkmark.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(currentVoicePreset == nil ? Color.secondary : Color.green)

                Text("当前音色")
                    .font(.headline)

                Spacer()
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(currentVoiceTitle)
                        .font(.callout.weight(.semibold))
                    Text(currentVoiceDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()
            }

            Button {
                voiceLibraryStartsWithEditor = false
                showVoiceLibrary = true
            } label: {
                Label("音色库", systemImage: "rectangle.grid.2x2")
            }
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.14), lineWidth: 1)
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

    private func deleteGeneratedAudio(_ audio: GeneratedAudio) {
        do {
            try store.deleteGeneratedAudio(audio.id)
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func exportFinalAudio() {
        guard let url = FilePanel.saveWAV(defaultName: "ttscc-combined.wav") else { return }
        do {
            try store.exportFinalAudio(to: url)
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

}

private struct GeneratedAudioReviewView: View {
    @Bindable var store: TaskStore
    @Binding var pendingDeleteAudio: GeneratedAudio?
    @Binding var actionError: String?
    @State private var playbackController = AudioPlaybackController()
    @State private var pendingRegenerateAudio: GeneratedAudio?
    @State private var pendingRegenerateText = ""
    @State private var isConfirmingRegenerateAll = false
    @State private var insertedDrafts: [InsertedAudioDraft] = []

    private var selectedCount: Int {
        store.generatedAudios.filter { $0.isSelected && $0.status == .completed && $0.audioPath != nil }.count
    }

    private var hasCompletedAudio: Bool {
        store.generatedAudios.contains { $0.status == .completed && $0.audioPath != nil }
    }

    private var canStart: Bool {
        !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("已生成音频")
                    .font(.headline)

                Spacer()

                Menu {
                    Button {
                        exportSelected(includeAll: false)
                    } label: {
                        Label("导出所选", systemImage: "checklist.checked")
                    }
                    .disabled(selectedCount == 0)

                    Button {
                        exportSelected(includeAll: true)
                    } label: {
                        Label("导出全部", systemImage: "tray.and.arrow.up")
                    }
                    .disabled(!hasCompletedAudio)

                    Divider()

                    Button {
                        isConfirmingRegenerateAll = true
                    } label: {
                        Label("重新生成全部", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.phase == .generatingSegments || store.phase == .concatenating || !canStart)
                } label: {
                    Label("更多", systemImage: "ellipsis.circle")
                }
            }

            LazyVStack(spacing: 8) {
                ForEach(store.generatedAudios) { audio in
                    GeneratedAudioRow(
                        audio: audio,
                        isRunning: store.phase == .generatingSegments || store.phase == .concatenating,
                        setSelected: { isSelected in
                            store.setGeneratedAudioSelection(audio.id, isSelected: isSelected)
                        },
                        play: {
                            play(audio)
                        },
                        regenerate: { draftText in
                            pendingRegenerateAudio = audio
                            pendingRegenerateText = draftText
                        },
                        insertBelow: {
                            insertedDrafts.append(InsertedAudioDraft(afterAudioID: audio.id))
                        },
                        export: {
                            exportSingle(audio)
                        },
                        delete: {
                            pendingDeleteAudio = audio
                        }
                    )

                    ForEach(insertedDrafts.filter { $0.afterAudioID == audio.id }) { draft in
                        InsertedAudioDraftRow(
                            ordinal: audio.ordinal + 1,
                            isRunning: store.phase == .generatingSegments || store.phase == .concatenating,
                            text: draftTextBinding(for: draft.id),
                            generate: {
                                commitInsertedDraft(draft)
                            },
                            delete: {
                                insertedDrafts.removeAll { $0.id == draft.id }
                            }
                        )
                    }
                }
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        }
        .onDisappear {
            playbackController.stop()
        }
        .confirmationDialog(
            "重新生成这条音频？",
            isPresented: Binding(
                get: { pendingRegenerateAudio != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingRegenerateAudio = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("重新生成", role: .destructive) {
                if let audio = pendingRegenerateAudio {
                    store.regenerateGeneratedAudio(audio.id, replacementText: pendingRegenerateText)
                }
                pendingRegenerateAudio = nil
                pendingRegenerateText = ""
            }
            Button("取消", role: .cancel) {
                pendingRegenerateAudio = nil
                pendingRegenerateText = ""
            }
        } message: {
            Text("会使用当前文本重新生成，并替换该条已有音频。最终合成音频需要重新合成。")
        }
        .confirmationDialog(
            "重新生成全部音频？",
            isPresented: $isConfirmingRegenerateAll,
            titleVisibility: .visible
        ) {
            Button("重新生成全部", role: .destructive) {
                store.startGeneration()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会按当前项目文本重新生成全部分段音频，并替换当前列表。最终合成音频需要重新合成。")
        }
    }

    private func play(_ audio: GeneratedAudio) {
        guard audio.status == .completed, let audioPath = audio.audioPath else { return }
        guard let sound = NSSound(contentsOfFile: audioPath, byReference: true) else { return }
        playbackController.play(sound)
    }

    private func exportSingle(_ audio: GeneratedAudio) {
        guard let audioPath = audio.audioPath else { return }
        let defaultName = URL(fileURLWithPath: audioPath).lastPathComponent
        guard let url = FilePanel.saveWAV(defaultName: defaultName) else { return }

        do {
            try store.exportGeneratedAudio(audio.id, to: url)
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func exportSelected(includeAll: Bool) {
        guard let directory = FilePanel.openDirectory() else { return }

        do {
            try store.exportSelectedGeneratedAudios(to: directory, includeAll: includeAll)
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func draftTextBinding(for draftID: UUID) -> Binding<String> {
        Binding(
            get: {
                insertedDrafts.first(where: { $0.id == draftID })?.text ?? ""
            },
            set: { newText in
                guard let index = insertedDrafts.firstIndex(where: { $0.id == draftID }) else { return }
                insertedDrafts[index].text = newText
            }
        )
    }

    private func commitInsertedDraft(_ draft: InsertedAudioDraft) {
        let text = insertedDrafts.first(where: { $0.id == draft.id })?.text ?? draft.text
        guard let insertedID = store.commitInsertedGeneratedAudio(after: draft.afterAudioID, text: text) else { return }
        insertedDrafts.removeAll { $0.id == draft.id }
        store.regenerateGeneratedAudio(insertedID)
    }
}

private struct InsertedAudioDraft: Identifiable, Equatable {
    let id: UUID
    let afterAudioID: GeneratedAudio.ID
    var text: String

    init(id: UUID = UUID(), afterAudioID: GeneratedAudio.ID, text: String = "") {
        self.id = id
        self.afterAudioID = afterAudioID
        self.text = text
    }
}

private struct InsertedAudioDraftRow: View {
    let ordinal: Int
    let isRunning: Bool
    @Binding var text: String
    var generate: () -> Void
    var delete: () -> Void

    private var canGenerate: Bool {
        !isRunning && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Toggle("", isOn: .constant(false))
                .labelsHidden()
                .disabled(true)
                .opacity(0.35)

            Text(String(format: "%02d", ordinal))
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Label("草稿", systemImage: "pencil")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                TextEditor(text: $text)
                    .font(.callout)
                    .frame(minHeight: 52, maxHeight: 104)
                    .padding(5)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                    }
                    .disabled(isRunning)
            }

            Spacer()

            Button(action: generate) {
                Image(systemName: "waveform")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canGenerate)
            .help("生成")

            Button(role: .destructive, action: delete) {
                Image(systemName: "trash")
                    .frame(width: 24, height: 24)
            }
            .disabled(isRunning)
            .help("删除草稿")
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        }
    }
}

private struct GeneratedAudioRow: View {
    let audio: GeneratedAudio
    let isRunning: Bool
    var setSelected: (Bool) -> Void
    var play: () -> Void
    var regenerate: (String) -> Void
    var insertBelow: () -> Void
    var export: () -> Void
    var delete: () -> Void
    @State private var draftText: String

    init(
        audio: GeneratedAudio,
        isRunning: Bool,
        setSelected: @escaping (Bool) -> Void,
        play: @escaping () -> Void,
        regenerate: @escaping (String) -> Void,
        insertBelow: @escaping () -> Void,
        export: @escaping () -> Void,
        delete: @escaping () -> Void
    ) {
        self.audio = audio
        self.isRunning = isRunning
        self.setSelected = setSelected
        self.play = play
        self.regenerate = regenerate
        self.insertBelow = insertBelow
        self.export = export
        self.delete = delete
        _draftText = State(initialValue: audio.text)
    }

    private var canUseAudio: Bool {
        audio.status == .completed && audio.audioPath != nil
    }

    private var canRegenerate: Bool {
        !isRunning && !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Toggle("", isOn: Binding(
                get: { audio.isSelected },
                set: setSelected
            ))
            .labelsHidden()
            .disabled(!canUseAudio)

            Text(String(format: "%02d", audio.ordinal))
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(statusColor)
                .frame(width: 28, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Label(statusText, systemImage: statusImage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(statusColor)

                    if audio.status == .running {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 48)
                    }
                }

                TextEditor(text: $draftText)
                    .font(.callout)
                    .frame(minHeight: 52, maxHeight: 104)
                    .padding(5)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                    }
                    .disabled(isRunning)
                    .onChange(of: audio.text) {
                        draftText = audio.text
                    }

                if let errorMessage = audio.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }

            Spacer()

            Button(action: play) {
                Image(systemName: "play.fill")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canUseAudio)
            .help("试听")

            Button {
                regenerate(draftText)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canRegenerate)
            .help("重新生成")

            Menu {
                Button {
                    insertBelow()
                } label: {
                    Label("向下新增一条", systemImage: "plus.square.on.square")
                }
                .disabled(isRunning)

                Divider()

                Button(action: export) {
                    Label("导出单条", systemImage: "square.and.arrow.up")
                }
                .disabled(!canUseAudio)

                Button(role: .destructive, action: delete) {
                    Label("删除文本和音频", systemImage: "trash")
                }
                .disabled(isRunning)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .frame(width: 24, height: 24)
            }
            .menuStyle(.borderlessButton)
            .help("更多")
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        }
    }

    private var statusText: String {
        switch audio.status {
        case .pending:
            audio.audioPath == nil ? "等待" : "待重新生成"
        case .running:
            "生成中"
        case .completed:
            "已生成"
        case .failed:
            "失败"
        }
    }

    private var statusImage: String {
        switch audio.status {
        case .pending:
            audio.audioPath == nil ? "circle" : "pencil.and.scribble"
        case .running:
            "waveform"
        case .completed:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        }
    }

    private var statusColor: Color {
        switch audio.status {
        case .pending:
            .secondary
        case .running:
            .accentColor
        case .completed:
            .green
        case .failed:
            .red
        }
    }
}

private struct AdvancedGenerationSettingsView: View {
    @Binding var settings: GenerationSettings

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                Text("运算设备")
                Picker("运算设备", selection: $settings.device) {
                    Text("自动").tag("auto")
                    Text("MPS").tag("mps")
                    Text("CPU").tag("cpu")
                    Text("CUDA").tag("cuda")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 260)
            }

            BoundedIntParameterRow(
                title: "Num beams",
                value: $settings.numBeams,
                range: 1...10,
                step: 1
            )
            BoundedDoubleParameterRow(
                title: "Length penalty",
                value: $settings.lengthPenalty,
                range: 0.1...5.0,
                step: 0.1,
                fractionDigits: 1
            )
            BoundedIntParameterRow(
                title: "Max mel tokens",
                value: $settings.maxMelTokens,
                range: 100...3000,
                step: 50
            )
            optionalStringRow("Emotion audio", value: $settings.emotionAudio)
            optionalStringRow("Emotion text", value: $settings.emotionText)
            optionalStringRow("Emotion vector", value: $settings.emotionVector)
            BoundedDoubleParameterRow(
                title: "Emotion weight",
                value: $settings.emotionWeight,
                range: 0.0...1.0,
                step: 0.05,
                fractionDigits: 2
            )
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

private struct BoundedDoubleParameterRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var fractionDigits: Int = 1
    var suffix: String?

    private var boundedValue: Binding<Double> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    var body: some View {
        GridRow {
            Text(title)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Stepper(value: boundedValue, in: range, step: step) {
                    TextField(
                        title,
                        value: boundedValue,
                        format: .number.precision(.fractionLength(fractionDigits))
                    )
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 96)
                }
                if let suffix {
                    Text(suffix)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct BoundedIntParameterRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    var suffix: String?

    private var boundedValue: Binding<Int> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    var body: some View {
        GridRow {
            Text(title)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Stepper(value: boundedValue, in: range, step: step) {
                    TextField(title, value: boundedValue, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 96)
                }
                if let suffix {
                    Text(suffix)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
