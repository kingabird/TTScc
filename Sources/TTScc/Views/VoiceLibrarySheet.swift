import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct VoiceLibrarySheet: View {
    @Bindable var store: TaskStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.themePalette) private var palette
    @State private var editorContext: VoicePresetEditorContext?
    @State private var deletingPreset: VoicePreset?
    @State private var errorMessage: String?
    @State private var playbackController = AudioPlaybackController()

    init(store: TaskStore, startsWithEditor: Bool = false) {
        self.store = store
        _editorContext = State(initialValue: startsWithEditor ? .new : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("选择音色")
                        .font(.title3.weight(.semibold))
                    Text("音色文件由软件统一保存和管理。")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("关闭") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
            }

            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 14)],
                    alignment: .leading,
                    spacing: 14
                ) {
                    NewVoicePresetCard {
                        editorContext = .new
                    }

                    ForEach(store.voicePresets) { preset in
                        VoicePresetCard(
                            preset: preset,
                            isSelected: store.generationSettings.voicePath == preset.audioPath,
                            select: {
                                store.applyVoicePreset(preset.id)
                                dismiss()
                            },
                            edit: {
                                editorContext = .edit(preset)
                            },
                            play: {
                                play(preset)
                            },
                            delete: {
                                deletingPreset = preset
                            }
                        )
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(22)
        .frame(minWidth: 620, minHeight: 460)
        .onAppear {
            store.refreshVoicePresets()
        }
        .onDisappear {
            playbackController.stop()
        }
        .sheet(item: $editorContext) { context in
            VoicePresetEditorSheet(store: store, context: context) { preset, shouldSelect in
                if shouldSelect {
                    store.applyVoicePreset(preset.id)
                    dismiss()
                }
            }
        }
        .confirmationDialog(
            "删除音色？",
            isPresented: Binding(
                get: { deletingPreset != nil },
                set: { if !$0 { deletingPreset = nil } }
            ),
            presenting: deletingPreset
        ) { preset in
            Button("删除音色和音频文件", role: .destructive) {
                delete(preset)
            }
            Button("取消", role: .cancel) { }
        } message: { preset in
            Text("将删除「\(preset.name)」以及软件内保存的音频文件。")
        }
    }

    private func delete(_ preset: VoicePreset) {
        do {
            try store.deleteVoicePreset(preset.id)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        deletingPreset = nil
    }

    private func play(_ preset: VoicePreset) {
        guard let sound = NSSound(contentsOfFile: preset.audioPath, byReference: true) else { return }
        playbackController.play(sound)
    }
}

private struct NewVoicePresetCard: View {
    let action: () -> Void
    @Environment(\.themePalette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(palette.accent)
                Text("新建音色")
                    .font(.headline)
                Text("拖拽音频并命名")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 128)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
        }
    }
}

private struct VoicePresetCard: View {
    let preset: VoicePreset
    let isSelected: Bool
    let select: () -> Void
    let edit: () -> Void
    let play: () -> Void
    let delete: () -> Void
    @Environment(\.themePalette) private var palette
    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "waveform.circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(isSelected ? palette.statusSuccess : palette.accent)

                    Spacer()

                    Button(action: play) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.borderless)
                    .help("试听音色")
                    .opacity(isHovered ? 1 : 0)

                    Menu {
                        Button("编辑", action: edit)
                        Button("删除", role: .destructive, action: delete)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .menuStyle(.borderlessButton)
                    .opacity(isHovered ? 1 : 0)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(preset.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(preset.fileName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(preset.updatedAt, style: .date)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .background(backgroundColor, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(borderColor, lineWidth: isSelected ? 1.5 : 1)
        }
        .onHover { isHovered = $0 }
    }

    private var backgroundColor: Color {
        if isSelected {
            return palette.accentSoft
        }
        if isHovered {
            return palette.surface
        }
        return palette.surfaceMuted
    }

    private var borderColor: Color {
        if isSelected {
            return palette.accent
        }
        if isHovered {
            return palette.borderStrong
        }
        return palette.border
    }
}

private enum VoicePresetEditorContext: Identifiable {
    case new
    case edit(VoicePreset)

    var id: String {
        switch self {
        case .new:
            "new"
        case let .edit(preset):
            preset.id.uuidString
        }
    }

    var title: String {
        switch self {
        case .new:
            "新建音色"
        case .edit:
            "编辑音色"
        }
    }

    var preset: VoicePreset? {
        switch self {
        case .new:
            nil
        case let .edit(preset):
            preset
        }
    }
}

private struct VoicePresetEditorSheet: View {
    @Bindable var store: TaskStore
    let context: VoicePresetEditorContext
    let onSaved: (VoicePreset, Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.themePalette) private var palette
    @State private var name: String
    @State private var audioURL: URL?
    @State private var isDropTargeted = false
    @State private var errorMessage: String?

    init(
        store: TaskStore,
        context: VoicePresetEditorContext,
        onSaved: @escaping (VoicePreset, Bool) -> Void
    ) {
        self.store = store
        self.context = context
        self.onSaved = onSaved
        _name = State(initialValue: context.preset?.name ?? "")
        _audioURL = State(initialValue: nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(context.title)
                .font(.title3.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                Text("名称")
                    .font(.headline)
                TextField("例如：旁白女声", text: $name)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("音频")
                    .font(.headline)

                VoiceAudioDropZone(
                    currentFileName: context.preset?.fileName,
                    selectedURL: audioURL,
                    isTargeted: isDropTargeted
                )
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDrop(providers)
                }
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
            }

            HStack {
                Spacer()
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("保存") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 460)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let droppedURL = droppedFileURL(from: item)
            Task { @MainActor in
                guard let droppedURL, isAudioFile(droppedURL) else {
                    errorMessage = "请拖拽音频文件。"
                    return
                }
                audioURL = droppedURL
                errorMessage = nil
                if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    name = droppedURL.deletingPathExtension().lastPathComponent
                }
            }
        }

        return true
    }

    private func save() {
        do {
            let preset: VoicePreset
            let shouldSelect: Bool

            if let existingPreset = context.preset {
                preset = try store.updateVoicePreset(existingPreset.id, name: name, sourceAudioURL: audioURL)
                shouldSelect = false
            } else {
                guard let audioURL else {
                    throw VoicePresetStoreError.emptyAudioPath
                }
                preset = try store.createVoicePreset(named: name, sourceAudioURL: audioURL)
                shouldSelect = true
            }

            errorMessage = nil
            onSaved(preset, shouldSelect)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func droppedFileURL(from item: Any?) -> URL? {
        if let url = item as? URL {
            return url
        }

        if let data = item as? Data {
            return URL(dataRepresentation: data, relativeTo: nil)
        }

        if let string = item as? String {
            return URL(string: string)
        }

        return nil
    }

    private func isAudioFile(_ url: URL) -> Bool {
        if let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
           contentType.conforms(to: .audio) {
            return true
        }

        guard let type = UTType(filenameExtension: url.pathExtension) else {
            return false
        }
        return type.conforms(to: .audio)
    }
}

private struct VoiceAudioDropZone: View {
    let currentFileName: String?
    let selectedURL: URL?
    let isTargeted: Bool
    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.badge.plus")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(isTargeted ? palette.accent : palette.textSecondary)

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isTargeted ? palette.accentSoft : palette.surfaceMuted)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(
                    isTargeted ? palette.accent : palette.border,
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: [7, 6])
                )
        }
    }

    private var title: String {
        if let selectedURL {
            return selectedURL.lastPathComponent
        }

        if currentFileName != nil {
            return "拖拽新音频到这里替换"
        }

        return "拖拽音频文件到这里"
    }

    private var detail: String {
        if selectedURL != nil {
            return "保存后会复制到软件音色库"
        }

        if let currentFileName {
            return "当前文件：\(currentFileName)"
        }

        return "支持系统识别的音频文件"
    }
}
