import AppKit
import SwiftUI

extension NSSound: PlayableAudio {
    var isAudioPlaying: Bool {
        isPlaying
    }

    func playAudio() {
        play()
    }

    func pauseAudio() {
        pause()
    }

    func resumeAudio() {
        resume()
    }

    func stopAudio() {
        stop()
    }
}

struct GenerateView: View {
    @Bindable var store: TaskStore
    @State private var pendingDeleteAudio: GeneratedAudio?
    @State private var actionError: String?
    @State private var isConfirmingRegenerateAll = false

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

    private var hasGeneratedOutput: Bool {
        hasGeneratedAudios || store.finalOutputPath != nil
    }

    var body: some View {
        generationWorkspacePane
        .onChange(of: store.generationSettings) {
            store.saveCurrentProject()
        }
        .onChange(of: store.splitSettings) {
            store.saveCurrentProject()
        }
        .onAppear {
            store.refreshVoicePresets()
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
            Text("会覆盖当前已生成的分段音频。最终合成音频需要重新合成。")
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
                if !hasGeneratedOutput {
                    Button {
                        store.selectedStep = .edit
                        store.saveCurrentProject()
                    } label: {
                        Label("上一步", systemImage: "chevron.left")
                    }
                }

                if hasGeneratedAudios {
                    Button {
                        store.startConcatenation()
                    } label: {
                        Label(store.phase == .completed ? "重新合成所选" : "合成所选", systemImage: "waveform.path")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!canConcatenate)

                    Button {
                        isConfirmingRegenerateAll = true
                    } label: {
                        Label("重新生成", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canStart)
                } else {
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
        .controlSize(.large)
        .font(.callout.weight(.semibold))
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

    private var generationWorkspacePane: some View {
        Group {
            if !hasGeneratedAudios && !isRunning {
                emptyAudioGenerationState
            } else {
                activeAudioGenerationState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyAudioGenerationState: some View {
        VStack(spacing: 16) {
            GenerationProgressView(store: store, showsDiagnosticLogs: false)
                .frame(maxWidth: 640)

            footerActions
                .frame(maxWidth: 640)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var activeAudioGenerationState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GenerationProgressView(store: store, showsDiagnosticLogs: false)

                if !store.generatedAudios.isEmpty {
                    GeneratedAudioReviewView(
                        store: store,
                        pendingDeleteAudio: $pendingDeleteAudio,
                        actionError: $actionError
                    )

                    synthesisStatusModule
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
    }

    private var synthesisStatusModule: some View {
        HStack(spacing: 10) {
            Image(systemName: synthesisStatusImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(synthesisStatusColor)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text("合成状态")
                    .font(.headline)
                Text(synthesisStatusText)
                    .font(.callout)
                    .foregroundStyle(synthesisStatusColor)
            }

            Spacer()
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.14), lineWidth: 1)
        }
    }

    private var synthesisStatusText: String {
        store.finalOutputPath == nil ? "未合成音频" : "已合成音频"
    }

    private var synthesisStatusImage: String {
        store.finalOutputPath == nil ? "waveform.path.badge.minus" : "checkmark.circle.fill"
    }

    private var synthesisStatusColor: Color {
        store.finalOutputPath == nil ? .secondary : .green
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

}

struct GenerationParameterSidebarView: View {
    @Bindable var store: TaskStore
    @State private var isAdvancedParametersExpanded = false
    @State private var showVoiceLibrary = false
    @State private var voiceLibraryStartsWithEditor = false
    @State private var voicePlaybackController = AudioPlaybackController()
    @State private var isVoiceCardHovered = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                generationParameterHeader

                Divider()

                voiceParameterSection
                commonParameterSection
                advancedParameterSection
            }
            .padding(18)
        }
        .background(.regularMaterial)
        .navigationTitle("生成参数")
        .onAppear {
            store.refreshVoicePresets()
        }
        .onDisappear {
            voicePlaybackController.stop()
        }
        .sheet(isPresented: $showVoiceLibrary) {
            VoiceLibrarySheet(store: store, startsWithEditor: voiceLibraryStartsWithEditor)
        }
    }

    private var generationParameterHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("生成参数")
                .font(.headline)

            Spacer()

            Button {
                store.resetGenerationParameters()
            } label: {
                Label("重置参数", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
        }
    }

    private var voiceParameterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("音色")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            voicePresetPanel
        }
    }

    private var commonParameterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("常用")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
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
        }
    }

    private var advancedParameterSection: some View {
        DisclosureGroup(isExpanded: $isAdvancedParametersExpanded) {
            AdvancedGenerationSettingsView(settings: $store.generationSettings)
                .padding(.top, 8)
        } label: {
            HStack {
                Text("高级")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .contentShape(Rectangle())
        }
    }

    private var voicePresetPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Spacer()

                Button {
                    playCurrentVoice()
                } label: {
                    Image(systemName: "play.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .disabled(currentVoiceAudioPath == nil)
                .help("试听音色")
                .opacity(isVoiceCardHovered || currentVoiceAudioPath != nil ? 1 : 0.75)

                ActionPopoverButton(
                    title: "音色操作",
                    systemImage: "ellipsis.circle",
                    showsTitle: false,
                    items: [
                        ActionPopoverItem(
                            id: "select-voice-preset",
                            title: "选择音色",
                            systemImage: "rectangle.grid.2x2",
                            action: openVoiceLibrary
                        ),
                        ActionPopoverItem(
                            id: "clear-selected-voice",
                            title: "清除选择",
                            systemImage: "xmark.circle",
                            isDisabled: currentVoiceAudioPath == nil,
                            action: {
                                store.clearSelectedVoicePreset()
                                voicePlaybackController.stop()
                            }
                        )
                    ]
                )
                .help("音色操作")
                .opacity(isVoiceCardHovered || currentVoiceAudioPath != nil ? 1 : 0.75)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(currentVoiceTitle)
                    .font(.headline)
                    .lineLimit(1)
                Text(currentVoiceDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(voiceCardBorderColor, lineWidth: isVoiceCardHovered ? 1.5 : 1)
        }
        .onHover { isVoiceCardHovered = $0 }
        .onTapGesture {
            openVoiceLibrary()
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
            return "外部音频"
        }

        return "选择音色"
    }

    private var currentVoiceDetail: String {
        if let currentVoicePreset {
            return currentVoicePreset.fileName
        }

        if !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: store.generationSettings.voicePath).lastPathComponent
        }

        return "生成前需要选择一个音色"
    }

    private var currentVoiceAudioPath: String? {
        let path = store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }

    private var voiceCardBorderColor: Color {
        if isVoiceCardHovered {
            return Color.accentColor.opacity(0.55)
        }
        return Color.secondary.opacity(0.22)
    }

    private func openVoiceLibrary() {
        voiceLibraryStartsWithEditor = false
        showVoiceLibrary = true
    }

    private func playCurrentVoice() {
        guard let path = currentVoiceAudioPath,
              let sound = NSSound(contentsOfFile: path, byReference: true) else { return }
        voicePlaybackController.play(sound)
    }
}

private struct GeneratedAudioReviewView: View {
    @Bindable var store: TaskStore
    @Binding var pendingDeleteAudio: GeneratedAudio?
    @Binding var actionError: String?
    @State private var playbackController = AudioPlaybackController()
    @State private var activePlaybackAudioID: GeneratedAudio.ID?
    @State private var playingAudioID: GeneratedAudio.ID?
    @State private var playbackProgress: Double = 0
    @State private var pendingRegenerateAudio: GeneratedAudio?
    @State private var pendingRegenerateText = ""
    @State private var insertedDrafts: [InsertedAudioDraft] = []
    private let playbackTimer = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    private var selectableAudioCount: Int {
        store.generatedAudios.filter { canSelect($0) }.count
    }

    private var selectedAudioCount: Int {
        store.generatedAudios.filter { canSelect($0) && $0.isSelected }.count
    }

    private var isAllSelectableAudioSelected: Bool {
        selectableAudioCount > 0 && selectedAudioCount == selectableAudioCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("已生成音频")
                    .font(.headline)

                Spacer()

                Toggle(isOn: Binding(
                    get: { isAllSelectableAudioSelected },
                    set: { store.setAllGeneratedAudioSelection($0) }
                )) {
                    Text("全选")
                }
                .toggleStyle(.checkbox)
                .disabled(selectableAudioCount == 0)

                Text("\(selectedAudioCount) / \(selectableAudioCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            LazyVStack(spacing: 8) {
                ForEach(store.generatedAudios) { audio in
                    GeneratedAudioRow(
                        audio: audio,
                        isRunning: store.phase == .generatingSegments || store.phase == .concatenating,
                        isPlaying: playingAudioID == audio.id,
                        playbackProgress: activePlaybackAudioID == audio.id ? playbackProgress : 0,
                        setSelected: { isSelected in
                            store.setGeneratedAudioSelection(audio.id, isSelected: isSelected)
                        },
                        play: {
                            togglePlayback(audio)
                        },
                        regenerate: { draftText in
                            pendingRegenerateAudio = audio
                            pendingRegenerateText = draftText
                        },
                        refreshWaveform: {
                            try? store.refreshGeneratedAudioWaveform(audio.id)
                        },
                        playFromWaveform: { progress in
                            playFromWaveform(audio, progress: progress)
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
        .onDisappear {
            playbackController.stop()
            activePlaybackAudioID = nil
            playingAudioID = nil
            playbackProgress = 0
        }
        .onReceive(playbackTimer) { _ in
            guard let activePlaybackAudioID else { return }
            playbackProgress = playbackController.progress(id: activePlaybackAudioID)
            playbackController.refreshPlaybackState()
            if let playingAudioID, !playbackController.isPlaying(id: playingAudioID) {
                self.playingAudioID = nil
            }
            if !playbackController.hasCurrentAudio(id: activePlaybackAudioID) {
                self.activePlaybackAudioID = nil
                playbackProgress = 0
            }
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
    }

    private func togglePlayback(_ audio: GeneratedAudio) {
        if let isPlaying = playbackController.toggleCurrent(id: audio.id) {
            activePlaybackAudioID = audio.id
            playingAudioID = isPlaying ? audio.id : nil
            playbackProgress = playbackController.progress(id: audio.id)
            return
        }

        guard audio.status == .completed, let audioPath = audio.audioPath else { return }
        guard let sound = NSSound(contentsOfFile: audioPath, byReference: true) else { return }
        let isPlaying = playbackController.toggle(sound, id: audio.id)
        activePlaybackAudioID = audio.id
        playingAudioID = isPlaying ? audio.id : nil
        playbackProgress = playbackController.progress(id: audio.id)
    }

    private func playFromWaveform(_ audio: GeneratedAudio, progress: Double) {
        guard audio.status == .completed, let audioPath = audio.audioPath else { return }
        guard let sound = NSSound(contentsOfFile: audioPath, byReference: true) else { return }
        playbackController.play(sound, id: audio.id, startProgress: progress)
        activePlaybackAudioID = audio.id
        playingAudioID = audio.id
        playbackProgress = playbackController.progress(id: audio.id)
    }

    private func canSelect(_ audio: GeneratedAudio) -> Bool {
        audio.status == .completed && audio.audioPath != nil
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

private struct ActionPopoverItem: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    var role: ButtonRole?
    var isDisabled: Bool = false
    var action: () -> Void
}

private struct ActionPopoverButton: View {
    let title: String
    let systemImage: String
    var showsTitle = true
    let items: [ActionPopoverItem]
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            if showsTitle {
                Label(title, systemImage: systemImage)
            } else {
                Image(systemName: systemImage)
                    .frame(width: 24, height: 24)
            }
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(items) { item in
                    ActionPopoverRow(item: item) {
                        isPresented = false
                        item.action()
                    }
                }
            }
            .padding(8)
            .frame(width: 180, alignment: .leading)
        }
    }
}

private struct ActionPopoverRow: View {
    let item: ActionPopoverItem
    var action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(role: item.role, action: action) {
            Label(item.title, systemImage: item.systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.borderless)
        .disabled(item.isDisabled)
        .foregroundStyle(foregroundStyle)
        .background(backgroundShape)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .onHover { isHovered = $0 }
        .opacity(item.isDisabled ? 0.45 : 1)
    }

    private var foregroundStyle: Color {
        item.role == .destructive ? .red : .primary
    }

    @ViewBuilder
    private var backgroundShape: some View {
        if isHovered && !item.isDisabled {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.accentColor.opacity(0.12))
        }
    }
}

private struct InsertedAudioDraftRow: View {
    let ordinal: Int
    let isRunning: Bool
    @Binding var text: String
    var generate: () -> Void
    var delete: () -> Void
    @State private var isHovered = false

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
                .stroke(rowBorderColor, lineWidth: isHovered ? 1.5 : 1)
        }
        .onHover { isHovered = $0 }
    }

    private var rowBorderColor: Color {
        isHovered ? Color.accentColor.opacity(0.45) : Color.secondary.opacity(0.14)
    }
}

private struct GeneratedAudioRow: View {
    let audio: GeneratedAudio
    let isRunning: Bool
    let isPlaying: Bool
    let playbackProgress: Double
    var setSelected: (Bool) -> Void
    var play: () -> Void
    var regenerate: (String) -> Void
    var refreshWaveform: () -> Void
    var playFromWaveform: (Double) -> Void
    var insertBelow: () -> Void
    var export: () -> Void
    var delete: () -> Void
    @State private var draftText: String
    @State private var isHovered = false

    init(
        audio: GeneratedAudio,
        isRunning: Bool,
        isPlaying: Bool,
        playbackProgress: Double,
        setSelected: @escaping (Bool) -> Void,
        play: @escaping () -> Void,
        regenerate: @escaping (String) -> Void,
        refreshWaveform: @escaping () -> Void,
        playFromWaveform: @escaping (Double) -> Void,
        insertBelow: @escaping () -> Void,
        export: @escaping () -> Void,
        delete: @escaping () -> Void
    ) {
        self.audio = audio
        self.isRunning = isRunning
        self.isPlaying = isPlaying
        self.playbackProgress = playbackProgress
        self.setSelected = setSelected
        self.play = play
        self.regenerate = regenerate
        self.refreshWaveform = refreshWaveform
        self.playFromWaveform = playFromWaveform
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
                statusLine

                textAndWaveformRow

                if let errorMessage = audio.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }

            Spacer()

            Button(action: play) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canUseAudio)
            .help(isPlaying ? "暂停" : "试听")

            Button {
                regenerate(draftText)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 24, height: 24)
            }
            .disabled(!canRegenerate)
            .help("重新生成")

            ActionPopoverButton(
                title: "更多",
                systemImage: "ellipsis.circle",
                showsTitle: false,
                items: [
                    ActionPopoverItem(
                        id: "insert-below",
                        title: "向下新增一条",
                        systemImage: "plus.square.on.square",
                        isDisabled: isRunning,
                        action: insertBelow
                    ),
                    ActionPopoverItem(
                        id: "export-single",
                        title: "导出单条",
                        systemImage: "square.and.arrow.up",
                        isDisabled: !canUseAudio,
                        action: export
                    ),
                    ActionPopoverItem(
                        id: "delete-audio",
                        title: "删除文本和音频",
                        systemImage: "trash",
                        role: .destructive,
                        isDisabled: isRunning,
                        action: delete
                    )
                ]
            )
            .help("更多操作")
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(rowBorderColor, lineWidth: isHovered ? 1.5 : 1)
        }
        .onHover { isHovered = $0 }
        .onAppear(perform: refreshWaveformIfNeeded)
        .onChange(of: audio.audioPath) {
            refreshWaveformIfNeeded()
        }
    }

    private var statusLine: some View {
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
    }

    private var textAndWaveformRow: some View {
        HStack(alignment: .top, spacing: 10) {
            TextEditor(text: $draftText)
                .font(.callout)
                .frame(minHeight: 58, maxHeight: 104)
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

            AudioWaveformView(
                peaks: audio.waveformPeaks,
                progress: playbackProgress,
                isEnabled: canUseAudio,
                onSeek: playFromWaveform
            )
            .frame(width: 192, height: 68)
        }
    }

    private func refreshWaveformIfNeeded() {
        guard canUseAudio else { return }
        refreshWaveform()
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

    private var rowBorderColor: Color {
        isHovered ? Color.accentColor.opacity(0.45) : Color.secondary.opacity(0.14)
    }
}

private struct AudioWaveformView: View {
    let peaks: [Double]
    let progress: Double
    let isEnabled: Bool
    var onSeek: (Double) -> Void

    private var displayPeaks: [Double] {
        peaks.isEmpty ? Array(repeating: 0.08, count: 32) : peaks
    }

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                guard !displayPeaks.isEmpty else { return }

                let clampedProgress = min(1, max(0, progress))
                let progressX = size.width * clampedProgress
                let barWidth = max(1, size.width / CGFloat(displayPeaks.count) * 0.55)
                let step = size.width / CGFloat(displayPeaks.count)
                let centerY = size.height / 2
                let minimumHeight: CGFloat = 2

                for (index, peak) in displayPeaks.enumerated() {
                    let normalizedPeak = min(1, max(0, peak))
                    let barHeight = max(minimumHeight, size.height * CGFloat(normalizedPeak))
                    let originX = CGFloat(index) * step + (step - barWidth) / 2
                    let rect = CGRect(
                        x: originX,
                        y: centerY - barHeight / 2,
                        width: barWidth,
                        height: barHeight
                    )
                    let path = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                    let baseColor = isEnabled ? Color.secondary.opacity(0.24) : Color.secondary.opacity(0.18)
                    let playedColor = isEnabled ? Color.secondary.opacity(0.48) : Color.secondary.opacity(0.18)
                    context.fill(path, with: .color(originX <= progressX ? playedColor : baseColor))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onEnded { value in
                    guard isEnabled, proxy.size.width > 0 else { return }
                    let progress = min(1, max(0, value.location.x / proxy.size.width))
                    onSeek(progress)
                }
            )
        }
        .background(Color.secondary.opacity(isEnabled ? 0.06 : 0.08), in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.secondary.opacity(isEnabled ? 0.12 : 0.16), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

private struct AdvancedGenerationSettingsView: View {
    @Binding var settings: GenerationSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text("运算设备")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("运算设备", selection: $settings.device) {
                    Text("自动").tag("auto")
                    Text("MPS").tag("mps")
                    Text("CPU").tag("cpu")
                    Text("CUDA").tag("cuda")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField(title, text: Binding(
                get: { value.wrappedValue ?? "" },
                set: { value.wrappedValue = $0.isEmpty ? nil : $0 }
            ))
            .textFieldStyle(.roundedBorder)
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
    @State private var isEditingValue = false
    @FocusState private var isValueFieldFocused: Bool

    private var boundedValue: Binding<Double> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    private var formattedValue: String {
        String(format: "%.\(fractionDigits)f", value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isEditingValue {
                        TextField(
                            title,
                            value: boundedValue,
                            format: .number.precision(.fractionLength(fractionDigits))
                        )
                        .modifier(ParameterValueFieldModifier(width: suffix == nil ? 58 : 68))
                        .focused($isValueFieldFocused)
                        .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Slider(value: boundedValue, in: range, step: step)
                .controlSize(.small)
        }
        .onChange(of: isEditingValue) { _, isEditing in
            if isEditing {
                isValueFieldFocused = true
            }
        }
        .onChange(of: isValueFieldFocused) { _, isFocused in
            if !isFocused {
                isEditingValue = false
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
    @State private var isEditingValue = false
    @FocusState private var isValueFieldFocused: Bool

    private var boundedValue: Binding<Int> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    private var doubleRange: ClosedRange<Double> {
        Double(range.lowerBound)...Double(range.upperBound)
    }

    private var sliderValue: Binding<Double> {
        Binding(
            get: { Double(value) },
            set: { newValue in
                let stepValue = max(Double(step), 1)
                let lowerBound = Double(range.lowerBound)
                let snappedValue = lowerBound + ((newValue - lowerBound) / stepValue).rounded() * stepValue
                value = min(max(Int(snappedValue), range.lowerBound), range.upperBound)
            }
        )
    }

    private var formattedValue: String {
        "\(value)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isEditingValue {
                        TextField(title, value: boundedValue, format: .number)
                            .modifier(ParameterValueFieldModifier(width: suffix == nil ? 58 : 68))
                            .focused($isValueFieldFocused)
                            .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Slider(value: sliderValue, in: doubleRange, step: Double(step))
                .controlSize(.small)
        }
        .onChange(of: isEditingValue) { _, isEditing in
            if isEditing {
                isValueFieldFocused = true
            }
        }
        .onChange(of: isValueFieldFocused) { _, isFocused in
            if !isFocused {
                isEditingValue = false
            }
        }
    }
}

private struct ParameterValueFieldModifier: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.caption.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .frame(width: width)
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1)
            }
    }
}

private struct ParameterValueTextModifier: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.caption.monospacedDigit())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .frame(width: width, alignment: .trailing)
    }
}
