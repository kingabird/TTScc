import SwiftUI

struct ContentView: View {
    @Bindable var store: TaskStore

    var body: some View {
        NavigationSplitView {
            List(selection: $store.selectedStep) {
                ForEach(WizardStep.allCases, id: \.self) { step in
                    Label(step.title, systemImage: step.systemImage)
                        .tag(step)
                        .disabled(step == .generate && !hasGeneratableSegments)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("TTScc")
        } detail: {
            Group {
                switch store.selectedStep {
                case .import:
                    ImportView(store: store)
                case .edit:
                    SegmentEditorView(store: store)
                case .generate:
                    GenerateView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            store.restoreRecentTask()
            if store.selectedStep == .generate && !hasGeneratableSegments {
                store.selectedStep = .edit
            }
        }
        .onChange(of: hasGeneratableSegments) { _, canGenerate in
            if !canGenerate && store.selectedStep == .generate {
                store.selectedStep = .edit
            }
        }
    }

    private var hasGeneratableSegments: Bool {
        store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

private extension WizardStep {
    var title: String {
        switch self {
        case .import:
            "Import"
        case .edit:
            "Edit Segments"
        case .generate:
            "Generate"
        }
    }

    var systemImage: String {
        switch self {
        case .import:
            "text.page"
        case .edit:
            "list.bullet.rectangle"
        case .generate:
            "waveform"
        }
    }
}
