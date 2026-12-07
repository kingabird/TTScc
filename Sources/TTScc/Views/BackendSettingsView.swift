import SwiftUI

struct BackendSettingsView: View {
    @Bindable var store: TaskStore
    @Environment(\.themePalette) private var palette
    @State private var usesCustomModelDirectory = false
    @State private var showsDiagnostics = false
    @State private var checks: [BackendSettingsCheck] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("后端设置")
                        .font(.title2.weight(.semibold))
                    Text("选择已安装的 IndexTTS 2.5 目录，设置会自动保存。")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 16) {
                    directoryRow("IndexTTS 2.5 目录", path: store.backendSettings.indexTTSRootPath) {
                        guard let url = FilePanel.openDirectory() else { return }
                        store.updateBackendIndexTTSRootPath(url.path)
                        refreshChecks()
                    }

                    Toggle("模型存放在其他位置", isOn: Binding(
                        get: { usesCustomModelDirectory },
                        set: { enabled in
                            usesCustomModelDirectory = enabled
                            if !enabled {
                                store.updateBackendModelDirectoryPath("")
                                refreshChecks()
                            }
                        }
                    ))
                    .toggleStyle(.checkbox)

                    if usesCustomModelDirectory {
                        directoryRow("模型目录", path: store.backendSettings.modelDirectoryPath ?? "") {
                            guard let url = FilePanel.openDirectory() else { return }
                            store.updateBackendModelDirectoryPath(url.path)
                            usesCustomModelDirectory = hasCustomModelDirectory
                            refreshChecks()
                        }
                    } else {
                        Text("自动使用 IndexTTS 目录中的 checkpoints_25 文件夹。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Divider()
                    HStack(alignment: .top, spacing: 12) {
                        configurationStatus
                        Spacer(minLength: 12)
                        Button("重新检查", systemImage: "arrow.clockwise") {
                            refreshChecks()
                        }
                    }
                }
                .padding(16)
                .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(palette.border, lineWidth: 1)
                }

                DisclosureGroup(isExpanded: $showsDiagnostics) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("仅检查路径、文件和 Python 可执行权限，不会加载模型或验证生成能力。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        ForEach(checks) { check in
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(check.title)
                                        .font(.callout.weight(.medium))
                                    Text(check.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                            } icon: {
                                Image(systemName: check.isPassing ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(check.isPassing ? palette.statusSuccess : palette.statusError)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
                } label: {
                    Button {
                        showsDiagnostics.toggle()
                    } label: {
                        Text("诊断详情")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(showsDiagnostics ? "已展开" : "已收起")
                }

                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .background(palette.windowBackground)
        .onAppear {
            // Reading existing settings must not rewrite an external model path.
            usesCustomModelDirectory = hasCustomModelDirectory
            refreshChecks()
        }
    }

    private var hasCustomModelDirectory: Bool {
        !(store.backendSettings.modelDirectoryPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    private var needsCustomModelDirectory: Bool {
        usesCustomModelDirectory && !hasCustomModelDirectory
    }

    private var failedChecks: [BackendSettingsCheck] {
        checks.filter { !$0.isPassing }
    }

    @ViewBuilder
    private var configurationStatus: some View {
        if store.backendSettings.indexTTSRootPath.isEmpty {
            Label("请先选择 IndexTTS 2.5 目录", systemImage: "folder")
                .foregroundStyle(.secondary)
        } else if needsCustomModelDirectory {
            Label("请选择模型目录；选择前仍使用默认位置。", systemImage: "folder")
                .foregroundStyle(.secondary)
        } else if !checks.isEmpty && failedChecks.isEmpty {
            Label("路径检查通过", systemImage: "checkmark.circle.fill")
                .foregroundStyle(palette.statusSuccess)
        } else if !failedChecks.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Label("配置需要检查", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(palette.statusError)
                Text("未通过：\(failedChecks.map(\.title).joined(separator: "、"))。请展开诊断详情查看路径。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func directoryRow(_ title: String, path: String, choose: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.callout.weight(.medium))
                Text(path.isEmpty ? "尚未选择" : path)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .help(path)
            }
            Spacer(minLength: 12)
            Button(path.isEmpty ? "选择…" : "更换…", systemImage: "folder", action: choose)
                .accessibilityLabel("\(path.isEmpty ? "选择" : "更换")\(title)")
        }
    }

    private func refreshChecks() {
        checks = store.backendSettingsChecks()
    }
}
