import SwiftUI

struct ProjectWorkflowView: View {
    @Bindable var store: TaskStore

    var body: some View {
        Group {
            switch store.selectedStep {
            case .import:
                ImportView(store: store)
            case .edit:
                SegmentEditorView(store: store)
            case .generate:
                generateWorkflowView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var generateWorkflowView: some View {
        if #available(macOS 15.0, *) {
            generationSplitView
                .toolbar(removing: .sidebarToggle)
        } else {
            generationSplitView
        }
    }

    private var generationSplitView: some View {
        NavigationSplitView {
            GenerationParameterSidebarView(store: store)
                .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
        } detail: {
            GenerateView(store: store)
        }
        .navigationSplitViewStyle(.balanced)
    }
}
