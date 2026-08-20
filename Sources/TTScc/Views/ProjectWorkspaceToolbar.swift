import SwiftUI

struct ProjectWorkspaceToolbarTitle: View {
    @Bindable var store: TaskStore

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(projectTitle)
                .font(.headline.weight(.semibold))
                .lineLimit(1)

            Text("·")
                .foregroundStyle(.tertiary)

            Text(statusText)
                .font(.callout.weight(.medium))
                .foregroundStyle(statusColor)
        }
        .frame(minHeight: 30)
        .padding(.vertical, 3)
        .modifier(WindowToolbarDragRegionModifier())
    }

    private var projectTitle: String {
        let sourceCandidates = [
            store.sourceText.split(whereSeparator: \.isNewline).first.map(String.init),
            store.segments.first?.text
        ]
        return sourceCandidates
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "未命名项目"
    }

    private var statusText: String {
        switch store.phase {
        case .idle:
            store.selectedStep == .generate ? "待生成" : "编辑分段"
        case .splitting:
            "拆分中"
        case .generatingSegments:
            "生成中"
        case .awaitingConcat:
            "待合成"
        case .concatenating:
            "合成中"
        case .completed:
            "已完成"
        case .failed:
            "失败"
        case .cancelled:
            "已取消"
        }
    }

    private var statusColor: Color {
        switch store.phase {
        case .completed:
            .green
        case .failed:
            .red
        case .cancelled:
            .orange
        case .generatingSegments, .awaitingConcat, .concatenating:
            .accentColor
        case .idle, .splitting:
            .secondary
        }
    }
}

private struct WindowToolbarDragRegionModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
        } else {
            content
        }
    }
}

struct ProjectWorkspaceToolbarActions: View {
    @Bindable var store: TaskStore

    var body: some View {
        if store.selectedStep == .generate {
            if hasGeneratedOutput {
                Button {
                    store.selectedStep = .edit
                    store.saveCurrentProject()
                } label: {
                    Label("编辑分段", systemImage: "text.badge.plus")
                }
            }

            WorkspaceExportButton(store: store)
        }
    }

    private var hasGeneratedOutput: Bool {
        !store.generatedAudios.isEmpty || store.finalOutputPath != nil
    }
}

private struct WorkspaceExportButton: View {
    @Bindable var store: TaskStore
    @State private var isPresented = false

    private var selectedGeneratedAudioCount: Int {
        store.generatedAudios.filter {
            $0.isSelected && $0.status == .completed && $0.audioPath != nil
        }.count
    }

    private var hasCompletedAudio: Bool {
        store.generatedAudios.contains { $0.status == .completed && $0.audioPath != nil }
    }

    private var hasSelectedTranscript: Bool {
        TextDocumentExportActions.hasSelectedTranscript(
            generatedAudios: store.generatedAudios,
            draftState: store.audioReviewDraftState
        )
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Label("导出", systemImage: "square.and.arrow.up")
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                WorkspaceExportRow(
                    title: "导出合成音频",
                    systemImage: "waveform.path.badge.plus",
                    isDisabled: store.finalOutputPath == nil
                ) {
                    isPresented = false
                    AudioExportActions.exportFinalAudio(from: store) { message in
                        store.errorMessage = message
                    }
                }

                WorkspaceExportRow(
                    title: "导出所选音频",
                    systemImage: "checklist.checked",
                    isDisabled: selectedGeneratedAudioCount == 0
                ) {
                    isPresented = false
                    AudioExportActions.exportGeneratedAudios(from: store, includeAll: false) { message in
                        store.errorMessage = message
                    }
                }

                WorkspaceExportRow(
                    title: "导出全部音频",
                    systemImage: "tray.and.arrow.up",
                    isDisabled: !hasCompletedAudio
                ) {
                    isPresented = false
                    AudioExportActions.exportGeneratedAudios(from: store, includeAll: true) { message in
                        store.errorMessage = message
                    }
                }

                WorkspaceExportRow(
                    title: "导出所选文稿",
                    systemImage: "doc.text",
                    isDisabled: !hasSelectedTranscript
                ) {
                    isPresented = false
                    TextDocumentExportActions.exportSelectedTranscript(
                        from: store,
                        draftState: store.audioReviewDraftState
                    ) { message in
                        store.errorMessage = message
                    }
                }
            }
            .padding(8)
            .frame(width: 180, alignment: .leading)
        }
    }
}

private struct WorkspaceExportRow: View {
    let title: String
    let systemImage: String
    let isDisabled: Bool
    var action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .foregroundStyle(isDisabled ? .tertiary : .primary)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered && !isDisabled ? Color.accentColor.opacity(0.12) : Color.clear)
        )
        .onHover { isHovered = $0 }
    }
}
