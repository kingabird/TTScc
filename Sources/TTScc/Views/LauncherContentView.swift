import SwiftUI

struct LauncherContentView: View {
    @Bindable var store: TaskStore
    @State private var sidebarVisibility: NavigationSplitViewVisibility = .all
    @Binding var selectedSection: SidebarSection
    var didOpenProject: () -> Void
    @Environment(\.themePalette) private var palette

    var body: some View {
        NavigationSplitView(columnVisibility: $sidebarVisibility) {
            List(selection: $selectedSection) {
                ForEach(SidebarSection.allCases, id: \.self) { section in
                    Label {
                        Text(section.title)
                    } icon: {
                        Image(systemName: section.systemImage)
                            .symbolRenderingMode(.monochrome)
                            .foregroundStyle(Color(nsColor: .labelColor))
                    }
                    .tag(section)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("TTScc")
            .modifier(BorderlessSidebarToolbar(visibility: $sidebarVisibility))
        } detail: {
            Group {
                switch selectedSection {
                case .importText:
                    ImportDraftView(store: store, didCreateProject: didOpenProject)
                case .existingProjects:
                    ExistingProjectsView(store: store, didOpenProject: didOpenProject)
                case .backendSettings:
                    BackendSettingsView(store: store)
                case .appearance:
                    AppearanceSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.windowBackground)
        }
    }
}

enum SidebarSection: String, CaseIterable {
    case importText
    case existingProjects
    case backendSettings
    case appearance
}

private extension SidebarSection {
    var title: String {
        switch self {
        case .importText:
            "导入文本"
        case .existingProjects:
            "已有项目"
        case .backendSettings:
            "后端设置"
        case .appearance:
            "外观"
        }
    }

    var systemImage: String {
        switch self {
        case .importText:
            "text.page"
        case .existingProjects:
            "folder"
        case .backendSettings:
            "gearshape"
        case .appearance:
            "circle.lefthalf.filled"
        }
    }
}
