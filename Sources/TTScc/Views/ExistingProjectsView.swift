import SwiftUI

struct ExistingProjectsView: View {
    @Bindable var store: TaskStore
    var didOpenProject: () -> Void
    @Environment(\.themePalette) private var palette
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
                    .foregroundStyle(palette.statusError)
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
    @Environment(\.themePalette) private var palette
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
                                .foregroundStyle(palette.textPrimary)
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
                .fill(isHovered ? palette.accentSoft : palette.surfaceMuted)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHovered ? palette.borderStrong : palette.border, lineWidth: 1)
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
            palette.statusSuccess
        case .failed:
            palette.statusError
        case .cancelled:
            palette.statusWarning
        case .generatingSegments, .awaitingConcat, .concatenating:
            palette.accent
        case .idle, .splitting:
            palette.textSecondary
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
