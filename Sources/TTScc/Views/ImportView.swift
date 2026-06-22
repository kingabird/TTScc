import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Bindable var store: TaskStore
    @State private var isDropTargeted = false

    private var rangeIsValid: Bool {
        store.splitSettings.maxCharacters >= store.splitSettings.minCharacters
            && store.splitSettings.minCharacters > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Import Text")
                    .font(.title2.weight(.semibold))
                Text("Paste text or drop a text file, then split it into editable segments.")
                    .foregroundStyle(.secondary)
            }

            TextEditor(text: $store.sourceText)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(.quaternary.opacity(isDropTargeted ? 0.55 : 0.2), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isDropTargeted ? Color.accentColor : .clear, lineWidth: 2)
                }
                .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
                    handleDrop(providers)
                }
                .frame(minHeight: 330)

            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 12) {
                GridRow {
                    Text("Min characters")
                    Stepper(value: $store.splitSettings.minCharacters, in: 1...5000) {
                        TextField("Min", value: $store.splitSettings.minCharacters, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
                GridRow {
                    Text("Max characters")
                    Stepper(value: $store.splitSettings.maxCharacters, in: 1...10000) {
                        TextField("Max", value: $store.splitSettings.maxCharacters, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
                GridRow {
                    Text("Silence ms")
                    Stepper(value: $store.splitSettings.silenceMilliseconds, in: 0...5000, step: 50) {
                        TextField("Silence", value: $store.splitSettings.silenceMilliseconds, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)
                    }
                }
            }

            if !rangeIsValid {
                Label("Max characters must be greater than or equal to min characters.", systemImage: "exclamationmark.triangle")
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
                    Label("Split Text", systemImage: "scissors")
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
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let droppedURL = item as? URL {
                    url = droppedURL
                } else if let data = item as? Data,
                          let urlString = String(data: data, encoding: .utf8) {
                    url = URL(string: urlString)
                } else {
                    url = nil
                }

                guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return }
                Task { @MainActor in
                    store.sourceText = text
                }
            }
            return true
        }

        if let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) {
            provider.loadObject(ofClass: NSString.self) { item, _ in
                guard let text = item as? String else { return }
                Task { @MainActor in
                    store.sourceText = text
                }
            }
            return true
        }

        return false
    }
}
