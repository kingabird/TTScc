import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Bindable var store: TaskStore

    var body: some View {
        ImportForm(
            sourceText: $store.sourceText,
            splitSettings: $store.splitSettings,
            phaseErrorMessage: phaseErrorMessage,
            nextAction: {
                store.splitSourceText()
            },
            changeAction: {
                store.saveCurrentProject()
            }
        )
    }

    private var phaseErrorMessage: String? {
        guard store.phase == .failed, store.selectedStep == .import else { return nil }
        return store.errorMessage
    }
}

struct ImportDraftView: View {
    @Bindable var store: TaskStore
    var didCreateProject: () -> Void
    @State private var draftSourceText = ""
    @State private var draftSplitSettings = SplitSettings()
    @State private var showsCloseProjectConfirmation = false
    @State private var creationError: String?

    var body: some View {
        ImportForm(
            sourceText: $draftSourceText,
            splitSettings: $draftSplitSettings,
            phaseErrorMessage: creationError,
            nextAction: {
                creationError = nil
                if store.requiresConfirmationBeforeImport {
                    showsCloseProjectConfirmation = true
                } else {
                    createProject()
                }
            },
            changeAction: {}
        )
        .confirmationDialog(
            "新建项目？",
            isPresented: $showsCloseProjectConfirmation,
            titleVisibility: .visible
        ) {
            Button("继续新建", role: .destructive) {
                createProject()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(closeProjectMessage)
        }
    }

    private var closeProjectMessage: String {
        var warnings: [String] = []
        if store.phase == .generatingSegments || store.phase == .concatenating {
            warnings.append("会取消当前正在运行的生成或合成任务。")
        }
        if store.hasUnsavedAudioReviewDrafts {
            warnings.append("音频审核页尚未提交的文字修改和新增草稿将被丢弃。")
        }
        warnings.append("当前项目已保存的内容会保留，并用导入文本创建新项目。")
        return warnings.joined(separator: "\n")
    }

    private func createProject() {
        guard store.createProjectFromImportedText(draftSourceText, splitSettings: draftSplitSettings) else {
            creationError = "当前项目保存失败，未创建新项目。请检查存储空间和文件权限后重试。"
            return
        }
        didCreateProject()
    }
}

private struct ImportForm: View {
    @Binding var sourceText: String
    @Binding var splitSettings: SplitSettings
    let phaseErrorMessage: String?
    let nextAction: () -> Void
    let changeAction: () -> Void
    @Environment(\.themePalette) private var palette
    @State private var isDropTargeted = false
    @State private var importError: String?

    private var rangeIsValid: Bool {
        splitSettings.maxCharacters >= splitSettings.minCharacters
            && splitSettings.minCharacters > 0
    }

    private var textStatistics: TextStatistics {
        TextStatistics(text: sourceText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            FileDropZone(
                hasText: !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                isTargeted: isDropTargeted,
                openTextFile: openTextFile
            )
            .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers)
            }
            .padding(.top, 12)

            SeparatorLabel("或")

            SourceTextEditor(text: $sourceText, statistics: textStatistics)

            SplitSettingsPanel(settings: $splitSettings)

            if !rangeIsValid {
                Label("最多字符必须大于或等于最少字符。", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
            }

            if let importError {
                Label(importError, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
            }

            if let phaseErrorMessage {
                Label(phaseErrorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.statusError)
            }

            HStack {
                Spacer()
                Button {
                    nextAction()
                } label: { Text("下一步") }
                .buttonStyle(.borderedProminent)
                .disabled(sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !rangeIsValid)
            }
        }
        .padding(24)
        .onChange(of: sourceText) {
            changeAction()
        }
        .onChange(of: splitSettings) {
            changeAction()
        }
        .background(palette.windowBackground)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let result = Result { try TextFileImporter.loadText(fromDroppedFileURLItem: item as Any) }
                Task { @MainActor in
                    applyImportResult(result)
                }
            }
            return true
        }

        if let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) {
            provider.loadObject(ofClass: NSString.self) { item, _ in
                guard let text = item as? String else { return }
                Task { @MainActor in
                    applyImportedText(text)
                }
            }
            return true
        }

        return false
    }

    private func openTextFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, .text, .rtf]

        guard panel.runModal() == .OK,
              let url = panel.url
        else {
            return
        }

        let result = Result { try TextFileImporter.loadText(from: url) }
        applyImportResult(result)
    }

    @MainActor
    private func applyImportResult(_ result: Result<String, Error>) {
        switch result {
        case let .success(text):
            applyImportedText(text)
        case let .failure(error):
            importError = error.localizedDescription
        }
    }

    @MainActor
    private func applyImportedText(_ text: String) {
        sourceText = text
        importError = nil
        changeAction()
    }
}

private struct FileDropZone: View {
    let hasText: Bool
    let isTargeted: Bool
    let openTextFile: () -> Void
    @Environment(\.themePalette) private var palette

    var body: some View {
        Button(action: openTextFile) {
            VStack(spacing: 12) {
                Image(systemName: hasText ? "doc.text.fill" : "arrow.down.doc")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(isTargeted ? palette.accent : palette.textSecondary)

                VStack(spacing: 5) {
                    Text(hasText ? "替换文本文件" : "拖拽文本文件到这里")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("支持 .txt、.md、.rtf，也可以点击打开文件")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
}

private struct SeparatorLabel: View {
    let title: String
    @Environment(\.themePalette) private var palette

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)
        }
    }
}

private struct SourceTextEditor: View {
    @Binding var text: String
    let statistics: TextStatistics
    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 210)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(palette.border, lineWidth: 1)
                    }

                if text.isEmpty {
                    Text("在此粘贴文本内容，或先从上方导入文件...")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                }
            }

            Text("\(statistics.characterCount) 字符 / \(statistics.sentenceCount) 条句子")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

private struct SplitSettingsPanel: View {
    @Binding var settings: SplitSettings
    @Environment(\.themePalette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text("拆分设置")
                .font(.headline)
                .frame(width: 76, alignment: .leading)

            settingStepper(title: "最少字符", value: $settings.minCharacters, range: 1...5000)
            settingStepper(title: "最多字符", value: $settings.maxCharacters, range: 1...10000)
            Spacer()
        }
        .padding(14)
        .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(palette.border, lineWidth: 1)
        }
    }

    private func settingStepper(title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .foregroundStyle(.secondary)
            Stepper(value: value, in: range) {
                TextField(title, value: value, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 88)
            }
        }
    }
}
