import AppKit
import SwiftUI

struct ContentView: View {
    @Bindable var store: TaskStore
    @Bindable var navigation: AppNavigationStore
    @Environment(\.openWindow) private var openWindow
    @AppStorage("lastOpenedProjectID") private var lastOpenedProjectID = ""
    @State private var selectedSection: SidebarSection = .importText
    @State private var rootContentMode: RootContentMode = .launcher
    @State private var didPrepareInitialSession = false
    @State private var handledNavigationCounter = 0
    @State private var pendingCommandOpenProject: SavedProject?

    var body: some View {
        Group {
            switch rootContentMode {
            case .launcher:
                launcherView
            case .workspace:
                workspaceView
            }
        }
        .onAppear {
            store.refreshSavedProjects()
            if !didPrepareInitialSession {
                didPrepareInitialSession = true
                // Reopening a window must not reload a snapshot over the live project.
                if store.hasCurrentProjectContent {
                    rootContentMode = .workspace
                } else if navigation.request == nil && !openLastProjectIfAvailable() {
                    selectedSection = .backendSettings
                }
                if store.selectedStep == .generate && !hasGeneratableSegments {
                    store.selectedStep = .edit
                }
            }
            // A menu action may have arrived before this view existed.
            handleNavigationRequest()
        }
        .onChange(of: selectedSection) { _, section in
            if section == .existingProjects {
                store.refreshSavedProjects()
            }
        }
        .onChange(of: navigation.requestCounter) {
            handleNavigationRequest()
        }
        .onChange(of: hasGeneratableSegments) { _, canGenerate in
            if !canGenerate && store.selectedStep == .generate {
                store.selectedStep = .edit
            }
        }
        .background(
            WindowAccessor { window in
                configureMainWindowChrome(window, usesWorkspaceChrome: rootContentMode == .workspace)
            }
        )
        .confirmationDialog(
            "关闭当前项目？",
            isPresented: Binding(
                get: { pendingCommandOpenProject != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingCommandOpenProject = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("关闭并打开", role: .destructive) {
                if let project = pendingCommandOpenProject {
                    openProjectInWorkspace(project)
                }
                pendingCommandOpenProject = nil
            }
            Button("取消", role: .cancel) {
                pendingCommandOpenProject = nil
            }
        } message: {
            Text(commandCloseProjectMessage)
        }
    }

    private var launcherView: some View {
        LauncherContentView(store: store, selectedSection: $selectedSection) {
            rememberLastOpenedProject()
            rootContentMode = .workspace
        }
    }

    @ViewBuilder
    private var workspaceView: some View {
        if #available(macOS 15.0, *) {
            workspaceContent
                .toolbar(removing: .title)
        } else {
            workspaceContent
        }
    }

    private var workspaceContent: some View {
        ProjectWorkflowView(store: store)
            .toolbar {
                if store.selectedStep == .generate {
                    ToolbarItem(placement: .navigation) {
                        Button {
                            toggleSystemSidebar()
                        } label: {
                            Label("显示/隐藏参数栏", systemImage: "sidebar.left")
                        }
                        .help("显示/隐藏参数栏")
                    }
                }

                if #available(macOS 26.0, *) {
                    ToolbarItem(placement: .principal) {
                        ProjectWorkspaceToolbarTitle(store: store)
                    }
                    .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .principal) {
                        ProjectWorkspaceToolbarTitle(store: store)
                    }
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    ProjectWorkspaceToolbarActions(store: store)
                }
            }
    }

    private var hasGeneratableSegments: Bool {
        store.segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var commandCloseProjectMessage: String {
        if store.phase == .generatingSegments || store.phase == .concatenating {
            return "会取消当前正在运行的生成任务，然后打开所选项目。"
        }
        return "当前项目会保持已保存状态，然后打开所选项目。"
    }

    private func handleNavigationRequest() {
        guard let request = navigation.request(after: handledNavigationCounter) else { return }
        handledNavigationCounter = navigation.requestCounter

        switch request {
        case .newProject:
            presentLauncher(.newProject)
        case .openProjects:
            presentLauncher(.openProjects)
        case let .openProject(projectID):
            store.refreshSavedProjects()
            guard let project = store.savedProjects.first(where: { $0.id == projectID }) else {
                presentLauncher(.openProjects)
                return
            }
            if store.hasCurrentProjectContent && project.id != store.currentProjectID {
                pendingCommandOpenProject = project
            } else {
                openProjectInWorkspace(project)
            }
        case .backendSettings:
            presentLauncher(.backendSettings)
        case .projectOpenedFromLauncher:
            rememberLastOpenedProject()
            rootContentMode = .workspace
        }
    }

    private func presentLauncher(_ entry: LauncherEntry) {
        switch entry {
        case .newProject:
            selectedSection = .importText
        case .openProjects:
            store.refreshSavedProjects()
            selectedSection = .existingProjects
        case .backendSettings:
            selectedSection = .backendSettings
        }

        if rootContentMode == .workspace {
            openWindow(id: AppWindowID.launcher)
            return
        }

        rootContentMode = .launcher
    }

    private func openProjectInWorkspace(_ project: SavedProject) {
        do {
            try store.openProject(project.id)
            rememberLastOpenedProject()
            rootContentMode = .workspace
        } catch {
            rootContentMode = .launcher
            selectedSection = .existingProjects
        }
    }

    @discardableResult
    private func openLastProjectIfAvailable() -> Bool {
        guard !store.savedProjects.isEmpty else { return false }

        let rememberedProjectID = UUID(uuidString: lastOpenedProjectID)
        let project = rememberedProjectID
            .flatMap { id in store.savedProjects.first { $0.id == id } }
            ?? store.savedProjects.first

        guard let project else { return false }
        openProjectInWorkspace(project)
        return true
    }

    private func rememberLastOpenedProject() {
        lastOpenedProjectID = store.currentProjectID.uuidString
    }

    private func toggleSystemSidebar() {
        NSApp.sendAction(#selector(NSSplitViewController.toggleSidebar(_:)), to: nil, from: nil)
    }
}

private enum RootContentMode {
    case launcher
    case workspace
}

private enum LauncherEntry {
    case newProject
    case openProjects
    case backendSettings
}
