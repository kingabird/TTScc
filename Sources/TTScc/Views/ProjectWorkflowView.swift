import SwiftUI

struct ProjectWorkflowView: View {
    @Bindable var store: TaskStore
    @State private var sidebarVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        Group {
            switch store.selectedStep {
            case .import:
                ImportView(store: store)
            case .edit:
                SegmentEditorView(store: store)
            case .generate:
                generationSplitView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var generationSplitView: some View {
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            GenerationParameterSidebarView(store: store)
                .modifier(BorderlessSidebarToolbar(visibility: $sidebarVisibility))
        } detail: {
            GenerateView(store: store)
        }
    }
}
