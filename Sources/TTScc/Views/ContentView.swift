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
            guard !didPrepareInitialSession else {
                store.refreshSavedProjects()
                return
            }

            didPrepareInitialSession = true
            selectedSection = .importText
            rootContentMode = .launcher
            store.refreshSavedProjects()
            if openLastProjectIfAvailable() {
                return
            }
            selectedSection = .backendSettings
            if store.selectedStep == .generate && !hasGeneratableSegments {
                store.selectedStep = .edit
            }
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
                configureMainWindowChrome(window)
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

                ToolbarItem(placement: .principal) {
                    ProjectWorkspaceToolbarTitle(store: store)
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
        guard let request = navigation.request else { return }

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

struct LauncherWindowView: View {
    @Bindable var store: TaskStore
    @Bindable var navigation: AppNavigationStore
    @State private var closeWindow: (() -> Void)?
    @State private var selectedSection: SidebarSection = .importText

    var body: some View {
        LauncherContentView(store: store, selectedSection: $selectedSection) {
            navigation.didOpenProjectFromLauncher()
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

private struct WindowAccessor: NSViewRepresentable {
    var onWindowChange: (NSWindow?) -> Void

    func makeNSView(context: Context) -> AccessorView {
        let view = AccessorView()
        view.onWindowChange = onWindowChange
        return view
    }

    func updateNSView(_ nsView: AccessorView, context: Context) {
        nsView.onWindowChange = onWindowChange
        nsView.notifyWindowChange()
    }

    final class AccessorView: NSView {
        var onWindowChange: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            notifyWindowChange()
        }

        func notifyWindowChange() {
            let currentWindow = window
            DispatchQueue.main.async { [weak self] in
                self?.onWindowChange?(currentWindow)
            }
        }
    }
}

private func configureMainWindowChrome(_ window: NSWindow?) {
    window?.titleVisibility = .hidden
    window?.toolbarStyle = .unifiedCompact
    window?.styleMask.remove(.fullSizeContentView)
    window?.titlebarAppearsTransparent = false
}

private struct LauncherContentView: View {
    @Bindable var store: TaskStore
    @Binding var selectedSection: SidebarSection
    var didOpenProject: () -> Void

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedSection) {
                ForEach(SidebarSection.allCases, id: \.self) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .tag(section)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("TTScc")
        } detail: {
            Group {
                switch selectedSection {
                case .importText:
                    ImportDraftView(store: store, didCreateProject: didOpenProject)
                case .existingProjects:
                    ExistingProjectsView(store: store, didOpenProject: didOpenProject)
                case .backendSettings:
                    BackendSettingsView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct ProjectWorkflowView: View {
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

private struct ProjectWorkspaceToolbarTitle: View {
    @Bindable var store: TaskStore

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(projectTitle)
                .font(.headline.weight(.semibold))
                .lineLimit(1)

            Text("·")
                .foregroundStyle(.tertiary)

            Text(statusText)
                .font(.callout.weight(.medium))
                .foregroundStyle(statusColor)
        }
        .modifier(WindowToolbarDragRegionModifier())
    }

    private var projectTitle: String {
        let sourceCandidates = [
            store.sourceText.split(whereSeparator: \.isNewline).first.map(String.init),
            store.segments.first?.text
        ]
        return sourceCandidates
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "未命名项目"
    }

    private var statusText: String {
        switch store.phase {
        case .idle:
            store.selectedStep == .generate ? "待生成" : "编辑分段"
        case .splitting:
            "拆分中"
        case .generatingSegments:
            "生成中"
        case .awaitingConcat:
            "待合成"
        case .concatenating:
            "合成中"
        case .completed:
            "已完成"
        case .failed:
            "失败"
        case .cancelled:
            "已取消"
        }
    }

    private var statusColor: Color {
        switch store.phase {
        case .completed:
            .green
        case .failed:
            .red
        case .cancelled:
            .orange
        case .generatingSegments, .awaitingConcat, .concatenating:
            .accentColor
        case .idle, .splitting:
            .secondary
        }
    }
}

private struct WindowToolbarDragRegionModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
        } else {
            content
        }
    }
}

private struct ProjectWorkspaceToolbarActions: View {
    @Bindable var store: TaskStore

    var body: some View {
        if store.selectedStep == .generate {
            if hasGeneratedOutput {
                Button {
                    store.selectedStep = .edit
                    store.saveCurrentProject()
                } label: {
                    Label("编辑分段", systemImage: "text.badge.plus")
                }
            }

            WorkspaceExportButton(store: store)
        }
    }

    private var hasGeneratedOutput: Bool {
        !store.generatedAudios.isEmpty || store.finalOutputPath != nil
    }
}

private struct WorkspaceExportButton: View {
    @Bindable var store: TaskStore
    @State private var isPresented = false

    private var selectedGeneratedAudioCount: Int {
        store.generatedAudios.filter {
            $0.isSelected && $0.status == .completed && $0.audioPath != nil
        }.count
    }

    private var hasCompletedAudio: Bool {
        store.generatedAudios.contains { $0.status == .completed && $0.audioPath != nil }
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Label("导出", systemImage: "square.and.arrow.up")
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                WorkspaceExportRow(
                    title: "导出合成",
                    systemImage: "waveform.path.badge.plus",
                    isDisabled: store.finalOutputPath == nil
                ) {
                    isPresented = false
                    AudioExportActions.exportFinalAudio(from: store) { message in
                        store.errorMessage = message
                    }
                }

                WorkspaceExportRow(
                    title: "导出所选",
                    systemImage: "checklist.checked",
                    isDisabled: selectedGeneratedAudioCount == 0
                ) {
                    isPresented = false
                    AudioExportActions.exportGeneratedAudios(from: store, includeAll: false) { message in
                        store.errorMessage = message
                    }
                }

                WorkspaceExportRow(
                    title: "导出全部",
                    systemImage: "tray.and.arrow.up",
                    isDisabled: !hasCompletedAudio
                ) {
                    isPresented = false
                    AudioExportActions.exportGeneratedAudios(from: store, includeAll: true) { message in
                        store.errorMessage = message
                    }
                }
            }
            .padding(8)
            .frame(width: 180, alignment: .leading)
        }
    }
}

private struct WorkspaceExportRow: View {
    let title: String
    let systemImage: String
    let isDisabled: Bool
    var action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .foregroundStyle(isDisabled ? .tertiary : .primary)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered && !isDisabled ? Color.accentColor.opacity(0.12) : Color.clear)
        )
        .onHover { isHovered = $0 }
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

enum SidebarSection: String, CaseIterable {
    case importText
    case existingProjects
    case backendSettings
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
        }
    }

    var systemImage: String {
        switch self {
        case .importText:
            "text.page"
        case .existingProjects:
            "tray.full"
        case .backendSettings:
            "gearshape"
        }
    }
}

private struct BackendSettingsView: View {
    @Bindable var store: TaskStore
    @State private var draftRootPath = ""
    @State private var draftModelDirectoryPath = ""
    @State private var checks: [BackendSettingsCheck] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("后端设置")
                        .font(.title2.weight(.semibold))
                    Text("配置本机 IndexTTS 目录和模型目录。Python 路径会自动推导。")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("IndexTTS 目录")
                            .frame(width: 120, alignment: .leading)
                        TextField("IndexTTS 目录", text: $draftRootPath)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            saveDraftPath()
                        } label: {
                            Label("保存", systemImage: "checkmark")
                        }

                        Button {
                            chooseIndexTTSDirectory()
                        } label: {
                            Label("选择", systemImage: "folder")
                        }
                    }

                    derivedPathRow("Python", value: store.backendSettings.indexTTSPythonPath)
                    derivedPathRow("推导模型目录", value: store.backendSettings.derivedModelDirectoryPath)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("模型目录")
                            .frame(width: 120, alignment: .leading)
                        TextField("留空使用推导模型目录", text: $draftModelDirectoryPath)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            saveDraftModelDirectory()
                        } label: {
                            Label("保存", systemImage: "checkmark")
                        }

                        Button {
                            chooseModelDirectory()
                        } label: {
                            Label("选择", systemImage: "folder")
                        }
                    }
                    derivedPathRow("当前模型目录", value: store.backendSettings.defaultModelDirectoryPath)
                    derivedPathRow("后端脚本", value: AppPaths.backendScript.path)

                    HStack(spacing: 10) {
                        Button {
                            checks = store.backendSettingsChecks()
                        } label: {
                            Label("测试配置", systemImage: "checkmark.circle")
                        }

                        Button {
                            store.resetBackendSettingsToDefault()
                            draftRootPath = store.backendSettings.indexTTSRootPath
                            draftModelDirectoryPath = store.backendSettings.modelDirectoryPath ?? ""
                            checks = store.backendSettingsChecks()
                        } label: {
                            Label("恢复默认", systemImage: "arrow.counterclockwise")
                        }
                    }
                }
                .padding(16)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                }

                if !checks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("检查结果")
                            .font(.headline)
                        ForEach(checks) { check in
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(check.title)
                                        .font(.callout.weight(.medium))
                                    Text(check.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .textSelection(.enabled)
                                }
                            } icon: {
                                Image(systemName: check.isPassing ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(check.isPassing ? Color.green : Color.red)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .onAppear {
            draftRootPath = store.backendSettings.indexTTSRootPath
            draftModelDirectoryPath = store.backendSettings.modelDirectoryPath ?? ""
            checks = store.backendSettingsChecks()
        }
    }

    private func derivedPathRow(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .frame(width: 120, alignment: .leading)
            Text(value)
                .font(.callout.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    private func chooseIndexTTSDirectory() {
        guard let url = FilePanel.openDirectory() else { return }
        draftRootPath = url.path
        saveDraftPath()
    }

    private func chooseModelDirectory() {
        guard let url = FilePanel.openDirectory() else { return }
        draftModelDirectoryPath = url.path
        saveDraftModelDirectory()
    }

    private func saveDraftPath() {
        store.updateBackendIndexTTSRootPath(draftRootPath)
        draftRootPath = store.backendSettings.indexTTSRootPath
        draftModelDirectoryPath = store.backendSettings.modelDirectoryPath ?? ""
        checks = store.backendSettingsChecks()
    }

    private func saveDraftModelDirectory() {
        store.updateBackendModelDirectoryPath(draftModelDirectoryPath)
        draftModelDirectoryPath = store.backendSettings.modelDirectoryPath ?? ""
        checks = store.backendSettingsChecks()
    }
}

struct ExistingProjectsView: View {
    @Bindable var store: TaskStore
    var didOpenProject: () -> Void
    @State private var errorMessage: String?
    @State private var pendingDeleteProject: SavedProject?
    @State private var pendingOpenProject: SavedProject?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("已有项目")
                        .font(.title2.weight(.semibold))
                    Text("\(store.savedProjects.count) 个项目")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.refreshSavedProjects()
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }

            if store.savedProjects.isEmpty {
                ContentUnavailableView(
                    "暂无项目",
                    systemImage: "tray",
                    description: Text("导入文本并拆分后，项目会出现在这里。")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.savedProjects) { project in
                            ProjectListRow(
                                project: project,
                                openAction: {
                                    open(project)
                                },
                                deleteAction: {
                                    pendingDeleteProject = project
                                }
                            )
                            .contextMenu {
                                Button(role: .destructive) {
                                    pendingDeleteProject = project
                                } label: {
                                    Label("删除项目", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(24)
        .onAppear {
            store.refreshSavedProjects()
        }
        .confirmationDialog(
            "删除项目？",
            isPresented: Binding(
                get: { pendingDeleteProject != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingDeleteProject = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                if let project = pendingDeleteProject {
                    delete(project)
                }
                pendingDeleteProject = nil
            }
            Button("取消", role: .cancel) {
                pendingDeleteProject = nil
            }
        } message: {
            Text("会删除项目记录，以及该项目托管的分段音频和合成音频。已导出的文件不受影响。")
        }
        .confirmationDialog(
            "关闭当前项目？",
            isPresented: Binding(
                get: { pendingOpenProject != nil },
                set: { isPresented in
                    if !isPresented {
                        pendingOpenProject = nil
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("关闭并打开", role: .destructive) {
                if let project = pendingOpenProject {
                    openConfirmed(project)
                }
                pendingOpenProject = nil
            }
            Button("取消", role: .cancel) {
                pendingOpenProject = nil
            }
        } message: {
            Text(closeProjectMessage)
        }
    }

    private func open(_ project: SavedProject) {
        if store.hasCurrentProjectContent && project.id != store.currentProjectID {
            pendingOpenProject = project
            return
        }
        openConfirmed(project)
    }

    private func openConfirmed(_ project: SavedProject) {
        do {
            try store.openProject(project.id)
            errorMessage = nil
            didOpenProject()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ project: SavedProject) {
        do {
            try store.deleteProject(project.id)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private var closeProjectMessage: String {
        if store.phase == .generatingSegments || store.phase == .concatenating {
            return "会取消当前正在运行的生成任务，然后打开所选项目。"
        }
        return "当前项目会保持已保存状态，然后打开所选项目。"
    }
}

private struct ProjectListRow: View {
    let project: SavedProject
    var openAction: () -> Void
    var deleteAction: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Button(action: openAction) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: phaseImage(for: project.snapshot.phase))
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(phaseColor(for: project.snapshot.phase))
                        .frame(width: 28, height: 28)
                        .background(phaseColor(for: project.snapshot.phase).opacity(0.12), in: RoundedRectangle(cornerRadius: 6))

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text(project.title)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Text(phaseText(for: project.snapshot.phase))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(phaseColor(for: project.snapshot.phase))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(phaseColor(for: project.snapshot.phase).opacity(0.12), in: Capsule())
                        }

                        Text(projectDetail(for: project))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Button(role: .destructive, action: deleteAction) {
                Image(systemName: "trash")
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .opacity(isHovered ? 1 : 0)
            .help("删除项目")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovered ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor).opacity(0.45))
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHovered ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06), lineWidth: 1)
        }
        .onHover { isHovered = $0 }
    }

    private func projectDetail(for project: SavedProject) -> String {
        "\(project.snapshot.segments.count) 段 · 更新于 \(project.updatedAt.formatted(date: .abbreviated, time: .shortened))"
    }

    private func phaseText(for phase: GenerationPhase) -> String {
        switch phase {
        case .idle:
            "草稿"
        case .splitting:
            "拆分中"
        case .generatingSegments:
            "生成中"
        case .awaitingConcat:
            "待合成"
        case .concatenating:
            "合成中"
        case .completed:
            "已完成"
        case .failed:
            "失败"
        case .cancelled:
            "已取消"
        }
    }

    private func phaseColor(for phase: GenerationPhase) -> Color {
        switch phase {
        case .completed:
            .green
        case .failed:
            .red
        case .cancelled:
            .orange
        case .generatingSegments, .awaitingConcat, .concatenating:
            .accentColor
        case .idle, .splitting:
            .secondary
        }
    }

    private func phaseImage(for phase: GenerationPhase) -> String {
        switch phase {
        case .completed:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        case .cancelled:
            "stop.circle"
        case .generatingSegments, .awaitingConcat, .concatenating:
            "waveform"
        case .idle, .splitting:
            "doc.text"
        }
    }
}
