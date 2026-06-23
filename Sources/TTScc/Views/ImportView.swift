import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Bindable var store: TaskStore
    @State private var isDropTargeted = false
    @State private var isManualInputPresented = false
    @State private var importError: String?

    private var rangeIsValid: Bool {
        store.splitSettings.maxCharacters >= store.splitSettings.minCharacters
            && store.splitSettings.minCharacters > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("导入文本")
                        .font(.title2.weight(.semibold))
                    Text("新建项目，拖拽或打开文本文件后开始拆分。")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.startNewProject()
                } label: {
                    Label("新建项目", systemImage: "plus")
                }
                Button {
                    isManualInputPresented = true
                } label: {
                    Label("输入文本", systemImage: "keyboard")
                }
                Button {
                    openTextFile()
                } label: {
                    Label("打开文本", systemImage: "doc")
                }
            }

            FileDropZone(
                hasText: !store.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                preview: sourcePreview,
                isTargeted: isDropTargeted,
                openTextFile: openTextFile,
                inputText: { isManualInputPresented = true }
            )
            .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers)
            }

            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 12) {
                GridRow {
                    Text("最少字符")
                    Stepper(value: $store.splitSettings.minCharacters, in: 1...5000) {
                        TextField("最少", value: $store.splitSettings.minCharacters, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
                GridRow {
                    Text("最多字符")
                    Stepper(value: $store.splitSettings.maxCharacters, in: 1...10000) {
                        TextField("最多", value: $store.splitSettings.maxCharacters, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
                GridRow {
                    Text("静音毫秒")
                    Stepper(value: $store.splitSettings.silenceMilliseconds, in: 0...5000, step: 50) {
                        TextField("静音", value: $store.splitSettings.silenceMilliseconds, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
            }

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
                } label: {
                    Label("下一步", systemImage: "arrow.right")
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !rangeIsValid)
            }
        }
        .padding(24)
        .onChange(of: store.sourceText) {
            store.saveRecentTask()
        }
        .onChange(of: store.splitSettings) {
            store.saveRecentTask()
        }
        .sheet(isPresented: $isManualInputPresented) {
            ManualTextInputSheet(sourceText: $store.sourceText) {
                store.saveRecentTask()
                isManualInputPresented = false
            }
        }
    }

    private var sourcePreview: String {
        let trimmed = store.sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return trimmed
            .split(whereSeparator: \.isNewline)
            .prefix(3)
            .joined(separator: "\n")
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
        panel.allowedContentTypes = [.plainText, .text]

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
        store.saveRecentTask()
    }
}

private struct FileDropZone: View {
    let hasText: Bool
    let preview: String
    let isTargeted: Bool
    let openTextFile: () -> Void
    let inputText: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(isTargeted ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        isTargeted ? Color.accentColor : Color.secondary.opacity(0.28),
                        style: StrokeStyle(lineWidth: isTargeted ? 2 : 1, dash: [7, 6])
                    )

                VStack(spacing: 14) {
                    Image(systemName: hasText ? "doc.text.fill" : "arrow.down.doc")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(isTargeted ? Color.accentColor : .secondary)

                    VStack(spacing: 6) {
                        Text(hasText ? "文本已导入" : "拖拽文本文件到这里")
                            .font(.headline)
                        Text(hasText ? "可以继续替换文件，或直接进入下一步拆分。" : "支持 .txt、.md 以及系统可识别的文本文件。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    if hasText {
                        Text(preview)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    HStack(spacing: 10) {
                        Button(action: openTextFile) {
                            Label("打开文本", systemImage: "folder")
                        }
                        .buttonStyle(.borderedProminent)

                        Button(action: inputText) {
                            Label("输入文本", systemImage: "keyboard")
                        }
                    }
                }
                .padding(28)
            }
            .frame(minHeight: 260)
        }
    }
}

private struct ManualTextInputSheet: View {
    @Binding var sourceText: String
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("输入文本")
                        .font(.title3.weight(.semibold))
                    Text("粘贴或手动输入要拆分的文本。")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("完成", action: done)
                    .buttonStyle(.borderedProminent)
            }

            TextEditor(text: $sourceText)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
                .frame(minWidth: 560, minHeight: 360)
        }
        .padding(20)
    }
}
