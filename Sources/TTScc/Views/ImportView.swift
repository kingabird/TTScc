import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Bindable var store: TaskStore
    @State private var isDropTargeted = false
    @State private var importError: String?

    private var rangeIsValid: Bool {
        store.splitSettings.maxCharacters >= store.splitSettings.minCharacters
            && store.splitSettings.minCharacters > 0
    }

    private var textStatistics: TextStatistics {
        TextStatistics(text: store.sourceText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("导入文本")
                        .font(.title2.weight(.semibold))
                    Text("拖拽或打开文本文件，也可以直接在下方粘贴编辑。")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.startNewProject()
                } label: {
                    Label("新建项目", systemImage: "plus")
                }
                Button {
                    openTextFile()
                } label: {
                    Label("打开文本", systemImage: "doc")
                }
            }

            FileDropZone(
                hasText: !store.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                isTargeted: isDropTargeted,
                openTextFile: openTextFile
            )
            .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers)
            }

            SeparatorLabel("或")

            SourceTextEditor(text: $store.sourceText, statistics: textStatistics)

            SplitSettingsPanel(settings: $store.splitSettings)

            if !rangeIsValid {
                Label("最多字符必须大于或等于最少字符。", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            if let importError {
                Label(importError, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            if store.phase == .failed, let message = store.errorMessage, store.selectedStep == .import {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button {
                    store.splitSourceText()
                } label: { Text("下一步") }
                .buttonStyle(.borderedProminent)
                .disabled(store.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !rangeIsValid)
            }
        }
        .padding(24)
        .onChange(of: store.sourceText) {
            store.saveCurrentProject()
        }
        .onChange(of: store.splitSettings) {
            store.saveCurrentProject()
        }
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
        store.sourceText = text
        importError = nil
        store.saveCurrentProject()
    }
}

private struct FileDropZone: View {
    let hasText: Bool
    let isTargeted: Bool
    let openTextFile: () -> Void

    var body: some View {
        Button(action: openTextFile) {
            VStack(spacing: 12) {
                Image(systemName: hasText ? "doc.text.fill" : "arrow.down.doc")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(isTargeted ? Color.accentColor : .secondary)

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
                .fill(isTargeted ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.secondary.opacity(0.26),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: [7, 6])
                )
        }
    }
}

private struct SeparatorLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(Color.secondary.opacity(0.18))
                .frame(height: 1)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(Color.secondary.opacity(0.18))
                .frame(height: 1)
        }
    }
}

private struct SourceTextEditor: View {
    @Binding var text: String
    let statistics: TextStatistics

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 210)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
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
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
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
