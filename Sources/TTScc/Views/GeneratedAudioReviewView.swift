import AppKit
import SwiftUI

struct GeneratedAudioReviewView: View {
    @Bindable var store: TaskStore
    @Binding var draftState: AudioReviewDraftState
    @Binding var pendingDeleteAudio: GeneratedAudio?
    @Binding var actionError: String?
    var scrollToGeneratedAudio: (GeneratedAudio.ID) -> Void = { _ in }
    @State private var playbackController = AudioPlaybackController()
    @State private var activePlaybackAudioID: GeneratedAudio.ID?
    @State private var playingAudioID: GeneratedAudio.ID?
    @State private var playbackProgress: Double = 0
    @State private var isContinuousPlaybackEnabled = false
    @State private var playbackQueue = GeneratedAudioPlaybackQueue()
    @State private var pendingRegenerateAudio: GeneratedAudio?
    @State private var pendingRegenerateText = ""
    @Environment(\.themePalette) private var palette
    private let playbackTimer = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    private var selectableAudioCount: Int {
        store.generatedAudios.filter { canSelect($0) }.count + selectableInsertedDrafts.count
    }

    private var selectedAudioCount: Int {
        store.generatedAudios.filter { canSelect($0) && $0.isSelected }.count
            + selectableInsertedDrafts.filter(\.isSelected).count
    }

    private var selectableInsertedDrafts: [PendingGeneratedAudioDraft] {
        draftState.insertedDrafts.filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var isAllSelectableAudioSelected: Bool {
        selectableAudioCount > 0 && selectedAudioCount == selectableAudioCount
    }

    private var allSelectableAudioSelection: Binding<Bool> {
        Binding(
            get: { isAllSelectableAudioSelected },
            set: setAllSelectableAudioSelection
        )
    }

    private var playableAudioIDs: [GeneratedAudio.ID] {
        store.generatedAudios.filter(canSelect).map(\.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Toggle(isOn: allSelectableAudioSelection) {
                    Text("全选")
                }
                .toggleStyle(.checkbox)
                .disabled(selectableAudioCount == 0)

                Text("\(selectedAudioCount) / \(selectableAudioCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    isContinuousPlaybackEnabled.toggle()
                } label: {
                    Image(systemName: "repeat")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(isContinuousPlaybackEnabled ? palette.accent : .secondary)
                .help(isContinuousPlaybackEnabled ? "关闭连续播放" : "连续播放")
            }
            .padding(.leading, GeneratedAudioReviewLayout.rowPadding)

            LazyVStack(spacing: 8) {
                ForEach(store.generatedAudios) { audio in
                    GeneratedAudioRow(
                        audio: audio,
                        draftText: draftTextBinding(for: audio),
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
                            draftState.insertedDrafts.append(PendingGeneratedAudioDraft(afterAudioID: audio.id))
                        },
                        export: {
                            exportSingle(audio)
                        },
                        delete: {
                            pendingDeleteAudio = audio
                        }
                    )

                    ForEach(draftState.insertedDrafts.filter { $0.afterAudioID == audio.id }) { draft in
                        InsertedAudioDraftRow(
                            ordinal: audio.ordinal + 1,
                            isRunning: store.phase == .generatingSegments || store.phase == .concatenating,
                            text: draftTextBinding(for: draft.id),
                            isSelected: insertedDraftSelectionBinding(for: draft.id),
                            generate: {
                                commitInsertedDraft(draft)
                            },
                            delete: {
                                draftState.insertedDrafts.removeAll { $0.id == draft.id }
                            }
                        )
                    }
                }
            }

            Toggle(isOn: allSelectableAudioSelection) {
                Text("全选")
            }
            .toggleStyle(.checkbox)
            .disabled(selectableAudioCount == 0)
            .padding(.leading, GeneratedAudioReviewLayout.rowPadding)
        }
        .onDisappear {
            playbackController.stop()
            playbackQueue.stop()
            activePlaybackAudioID = nil
            playingAudioID = nil
            playbackProgress = 0
        }
        .onChange(of: isContinuousPlaybackEnabled) {
            if !isContinuousPlaybackEnabled {
                playbackQueue.stop()
            }
        }
        .onReceive(playbackTimer) { _ in
            guard let activePlaybackAudioID else { return }
            let wasPlaying = playbackController.isPlaying(id: activePlaybackAudioID)
            playbackProgress = playbackController.progress(id: activePlaybackAudioID)
            playbackController.refreshPlaybackState()
            if !playbackController.hasCurrentAudio(id: activePlaybackAudioID) {
                self.activePlaybackAudioID = nil
                self.playingAudioID = nil
                playbackProgress = 0
                if wasPlaying {
                    advanceContinuousPlayback()
                }
                return
            }
            if let playingAudioID, !playbackController.isPlaying(id: playingAudioID) {
                self.playingAudioID = nil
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
            if isPlaying {
                configureContinuousPlayback(from: audio.id)
                scrollToGeneratedAudio(audio.id)
            } else {
                playbackQueue.stop()
            }
            return
        }

        beginPlayback(audio)
    }

    private func playFromWaveform(_ audio: GeneratedAudio, progress: Double) {
        beginPlayback(audio, progress: progress)
    }

    private func beginPlayback(_ audio: GeneratedAudio, progress: Double = 0) {
        guard let sound = playableSound(for: audio) else { return }
        configureContinuousPlayback(from: audio.id)
        playbackController.play(sound, id: audio.id, startProgress: progress)
        activePlaybackAudioID = audio.id
        playingAudioID = audio.id
        playbackProgress = playbackController.progress(id: audio.id)
        scrollToGeneratedAudio(audio.id)
    }

    private func advanceContinuousPlayback() {
        guard isContinuousPlaybackEnabled else { return }

        while let nextAudioID = playbackQueue.nextAudioID() {
            guard let nextAudio = store.generatedAudios.first(where: { $0.id == nextAudioID }),
                  let sound = playableSound(for: nextAudio) else { continue }

            playbackController.play(sound, id: nextAudio.id, startProgress: 0)
            activePlaybackAudioID = nextAudio.id
            playingAudioID = nextAudio.id
            playbackProgress = playbackController.progress(id: nextAudio.id)
            scrollToGeneratedAudio(nextAudio.id)
            return
        }

        playbackQueue.stop()
    }

    private func configureContinuousPlayback(from audioID: GeneratedAudio.ID) {
        if isContinuousPlaybackEnabled {
            playbackQueue.start(from: audioID, playableAudioIDs: playableAudioIDs)
        } else {
            playbackQueue.stop()
        }
    }

    private func playableSound(for audio: GeneratedAudio) -> NSSound? {
        guard canSelect(audio), let audioPath = audio.audioPath else { return nil }
        return NSSound(contentsOfFile: audioPath, byReference: true)
    }

    private func setAllSelectableAudioSelection(_ isSelected: Bool) {
        store.setAllGeneratedAudioSelection(isSelected)
        for index in draftState.insertedDrafts.indices where selectableInsertedDrafts.contains(where: { $0.id == draftState.insertedDrafts[index].id }) {
            draftState.insertedDrafts[index].isSelected = isSelected
        }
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

    private func draftTextBinding(for audio: GeneratedAudio) -> Binding<String> {
        Binding(
            get: { draftState.textOverrides[audio.id] ?? audio.text },
            set: { newText in
                if newText == audio.text {
                    draftState.textOverrides.removeValue(forKey: audio.id)
                } else {
                    draftState.textOverrides[audio.id] = newText
                }
            }
        )
    }

    private func draftTextBinding(for draftID: UUID) -> Binding<String> {
        Binding(
            get: {
                draftState.insertedDrafts.first(where: { $0.id == draftID })?.text ?? ""
            },
            set: { newText in
                guard let index = draftState.insertedDrafts.firstIndex(where: { $0.id == draftID }) else { return }
                draftState.insertedDrafts[index].text = newText
            }
        )
    }

    private func insertedDraftSelectionBinding(for draftID: UUID) -> Binding<Bool> {
        Binding(
            get: {
                draftState.insertedDrafts.first(where: { $0.id == draftID })?.isSelected ?? false
            },
            set: { isSelected in
                guard let index = draftState.insertedDrafts.firstIndex(where: { $0.id == draftID }) else { return }
                draftState.insertedDrafts[index].isSelected = isSelected
            }
        )
    }

    private func commitInsertedDraft(_ draft: PendingGeneratedAudioDraft) {
        let text = draftState.insertedDrafts.first(where: { $0.id == draft.id })?.text ?? draft.text
        guard let insertedID = store.commitInsertedGeneratedAudio(after: draft.afterAudioID, text: text) else { return }
        draftState.insertedDrafts.removeAll { $0.id == draft.id }
        store.regenerateGeneratedAudio(insertedID)
    }
}

private enum GeneratedAudioReviewLayout {
    static let rowPadding: CGFloat = 10
}

private struct InsertedAudioDraftRow: View {
    let ordinal: Int
    let isRunning: Bool
    @Binding var text: String
    @Binding var isSelected: Bool
    var generate: () -> Void
    var delete: () -> Void
    @Environment(\.themePalette) private var palette
    @State private var isHovered = false

    private var canGenerate: Bool {
        !isRunning && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Toggle("", isOn: $isSelected)
                .labelsHidden()
                .disabled(isRunning || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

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
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(palette.border, lineWidth: 1)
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
        .padding(GeneratedAudioReviewLayout.rowPadding)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(rowBorderColor, lineWidth: isHovered ? 1.5 : 1)
        }
        .onHover { isHovered = $0 }
    }

    private var rowBorderColor: Color {
        isHovered ? palette.borderStrong : palette.border
    }
}

private struct GeneratedAudioRow: View {
    let audio: GeneratedAudio
    @Binding var draftText: String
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
    @Environment(\.themePalette) private var palette
    @State private var isHovered = false

    init(
        audio: GeneratedAudio,
        draftText: Binding<String>,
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
        _draftText = draftText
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
                        .foregroundStyle(palette.statusError)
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
        .padding(GeneratedAudioReviewLayout.rowPadding)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(rowBorderColor, lineWidth: isHovered || isPlaying ? 1.5 : 1)
        }
        .onHover { isHovered = $0 }
        .onAppear(perform: refreshWaveformIfNeeded)
        .onChange(of: audio.audioPath) {
            refreshWaveformIfNeeded()
        }
        .id(audio.id)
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
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 6))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(palette.border, lineWidth: 1)
                }
                .disabled(isRunning)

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
            audio.audioPath == nil ? "待生成" : "待重新生成"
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
            palette.textSecondary
        case .running:
            palette.accent
        case .completed:
            palette.statusSuccess
        case .failed:
            palette.statusError
        }
    }

    private var rowBorderColor: Color {
        isHovered || isPlaying ? palette.borderStrong : palette.border
    }
}
