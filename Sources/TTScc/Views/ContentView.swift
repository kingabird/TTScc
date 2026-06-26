import SwiftUI

struct ContentView: View {
    @Bindable var store: TaskStore
    @State private var selectedSection: SidebarSection = .importText
    @State private var existingProjectsMode: ExistingProjectsMode = .list
    @State private var didPrepareInitialSession = false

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
                    ProjectWorkflowView(store: store, showsSegmentBackButton: true)
                case .existingProjects:
                    switch existingProjectsMode {
                    case .list:
                        ExistingProjectsView(store: store) {
                            existingProjectsMode = .editing
                        }
                    case .editing:
                        ProjectWorkflowView(
                            store: store,
                            showsSegmentBackButton: false,
                            returnToProjectList: {
                                existingProjectsMode = .list
                                store.refreshSavedProjects()
                            }
                        )
                    }
                case .backendSettings:
                    BackendSettingsView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            guard !didPrepareInitialSession else {
                store.refreshSavedProjects()
                return
            }

            didPrepareInitialSession = true
            selectedSection = .importText
            existingProjectsMode = .list
            store.startNewProject()
            store.refreshSavedProjects()
            if store.selectedStep == .generate && !hasGeneratableSegments {
                store.selectedStep = .edit
            }
        }
        .onChange(of: selectedSection) { _, section in
            switch section {
            case .importText:
                existingProjectsMode = .list
                store.startNewProject()
            case .existingProjects:
                existingProjectsMode = .list
                store.refreshSavedProjects()
            case .backendSettings:
                existingProjectsMode = .list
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

private struct ProjectWorkflowView: View {
    @Bindable var store: TaskStore
    let showsSegmentBackButton: Bool
    var returnToProjectList: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if let returnToProjectList {
                HStack(spacing: 12) {
                    Button(action: returnToProjectList) {
                        Label("项目列表", systemImage: "chevron.left")
                    }

                    Divider()
                        .frame(height: 18)

                    Text("编辑已有项目")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)

                Divider()
            }

            Group {
                switch store.selectedStep {
                case .import:
                    ImportView(store: store)
                case .edit:
                    SegmentEditorView(store: store, showsPreviousButton: showsSegmentBackButton)
                case .generate:
                    GenerateView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private enum SidebarSection: String, CaseIterable {
    case importText
    case existingProjects
    case backendSettings
}

private enum ExistingProjectsMode {
    case list
    case editing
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
    }

    private func open(_ project: SavedProject) {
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
