import SwiftUI

struct LauncherWindowView: View {
    @Bindable var store: TaskStore
    @Bindable var navigation: AppNavigationStore
    @Environment(\.openWindow) private var openWindow
    @State private var closeWindow: (() -> Void)?
    @State private var selectedSection: SidebarSection = .importText

    var body: some View {
        LauncherContentView(store: store, selectedSection: $selectedSection) {
            navigation.didOpenProjectFromLauncher {
                openWindow(id: AppWindowID.workspace)
            }
            closeWindow?()
        }
        .background(
            WindowAccessor { window in
                closeWindow = { [weak window] in
                    window?.close()
                }
            }
        )
        .onAppear {
            applyNavigationRequest()
        }
        .onChange(of: navigation.requestCounter) {
            applyNavigationRequest()
        }
    }

    private func applyNavigationRequest() {
        guard let request = navigation.request else { return }

        switch request {
        case .newProject:
            selectedSection = .importText
        case .openProjects:
            store.refreshSavedProjects()
            selectedSection = .existingProjects
        case .backendSettings:
            selectedSection = .backendSettings
        case .openProject, .projectOpenedFromLauncher:
            break
        }
    }
}
