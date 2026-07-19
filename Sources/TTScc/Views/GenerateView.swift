import AppKit
import SwiftUI

struct GenerateView: View {
    @Bindable var store: TaskStore
    @Environment(\.themePalette) private var palette
    @State private var pendingDeleteAudio: GeneratedAudio?
    @State private var actionError: String?
    @State private var audioReviewDraftState = AudioReviewDraftState()
    @State private var isConfirmingRegenerateAll = false
    @State private var isConfirmingRegenerateSelected = false

    private var canStart: Bool {
        !isRunning
            && !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var isRunning: Bool {
        store.phase == .generatingSegments || store.phase == .concatenating
    }

    private var canConcatenate: Bool {
        !isRunning
            && !hasSelectedAudioAwaitingGeneration
            && store.generatedAudios.contains {
            $0.isSelected && $0.status == .completed && $0.audioPath != nil
        }
    }

    private var selectedRegenerationCount: Int {
        store.generatedAudios.filter { audio in
            audio.isSelected
                && store.segments.contains { segment in
                    segment.id == audio.segmentID
                        && !segment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }
        }.count + audioReviewDraftState.insertedDrafts.filter {
            $0.isSelected && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count
    }

    private var hasSelectedAudioAwaitingGeneration: Bool {
        audioReviewDraftState.insertedDrafts.contains {
            $0.isSelected && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } || store.generatedAudios.contains { audio in
            guard audio.isSelected else { return false }
            let hasEditedText = audioReviewDraftState.textOverrides[audio.id]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) != audio.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                ?? false
            return hasEditedText || audio.status != .completed || audio.audioPath == nil
        }
    }

    private var canRegenerateSelected: Bool {
        !isRunning
            && selectedRegenerationCount > 0
            && !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
            "重新生成已选 \(selectedRegenerationCount) 条音频？",
            isPresented: $isConfirmingRegenerateSelected,
            titleVisibility: .visible
        ) {
            Button("重新生成已选", role: .destructive) {
                regenerateSelectedAudios()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会覆盖已选条目的音频；未选音频保持不变。最终合成音频需要重新合成。")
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
                        TextDocumentExportActions.exportSelectedTranscript(
                            from: store,
                            draftState: audioReviewDraftState
                        ) { message in
                            actionError = message
                        }
                    } label: {
                        Label("导出所选文稿", systemImage: "doc.text")
                    }
                    .buttonStyle(.bordered)
                    .disabled(
                        !TextDocumentExportActions.hasSelectedTranscript(
                            generatedAudios: store.generatedAudios,
                            draftState: audioReviewDraftState
                        )
                    )

                    Button {
                        store.startConcatenation()
                    } label: {
                        Label(store.phase == .completed ? "重新合成所选" : "合成所选", systemImage: "waveform.path")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!canConcatenate)

                    Button {
                        isConfirmingRegenerateSelected = true
                    } label: {
                        Label("重新生成已选 \(selectedRegenerationCount)", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!canRegenerateSelected)

                    Button {
                        isConfirmingRegenerateAll = true
                    } label: {
                        Label("重新生成全部", systemImage: "arrow.clockwise")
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
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    GenerationProgressView(store: store, showsDiagnosticLogs: false)

                    if !store.generatedAudios.isEmpty {
                        GeneratedAudioReviewView(
                            store: store,
                            draftState: $audioReviewDraftState,
                            pendingDeleteAudio: $pendingDeleteAudio,
                            actionError: $actionError,
                            scrollToGeneratedAudio: { audioID in
                                withAnimation {
                                    proxy.scrollTo(audioID, anchor: .center)
                                }
                            }
                        )

                        synthesisStatusModule
                    }

                    if let actionError {
                        Label(actionError, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(palette.statusError)
                            .textSelection(.enabled)
                    }

                    DiagnosticLogView(store: store)

                    footerActions
                }
                .padding(.top, GenerateWorkspaceLayout.activeTopInset)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }

    private func regenerateSelectedAudios() {
        let selectedAudioIDs = Set(
            store.generatedAudios
                .filter(\.isSelected)
                .map(\.id)
        )
        guard store.regenerateSelectedGeneratedAudios(
            request: audioReviewDraftState.regenerationRequest()
        ) else { return }
        audioReviewDraftState.removeSubmittedSelections(selectedAudioIDs: selectedAudioIDs)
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
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(palette.border, lineWidth: 1)
        }
    }

    private var synthesisStatusText: String {
        store.finalOutputPath == nil ? "未合成音频" : "已合成音频"
    }

    private var synthesisStatusImage: String {
        store.finalOutputPath == nil ? "waveform.path.badge.minus" : "checkmark.circle.fill"
    }

    private var synthesisStatusColor: Color {
        store.finalOutputPath == nil ? palette.textSecondary : palette.statusSuccess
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

private enum GenerateWorkspaceLayout {
    static let activeTopInset: CGFloat = 4
}
