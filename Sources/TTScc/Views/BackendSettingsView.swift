import SwiftUI

struct BackendSettingsView: View {
    @Bindable var store: TaskStore
    @Environment(\.themePalette) private var palette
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
                    Picker("版本", selection: selectedVersionBinding) {
                        Text("IndexTTS 2").tag(IndexTTSVersion.v2)
                        Text("IndexTTS 2.5").tag(IndexTTSVersion.v2_5)
                    }
                    .pickerStyle(.segmented)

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
                    derivedPathRow("IndexTTS 适配器", value: AppPaths.backendAdapterScript.path)

                    HStack(spacing: 10) {
                        Button {
                            checks = store.backendSettingsChecks()
                        } label: {
                            Label("测试配置", systemImage: "checkmark.circle")
                        }

                        Button {
                            store.resetBackendSettingsToDefault()
                            refreshDraftsAndChecks()
                        } label: {
                            Label("恢复默认", systemImage: "arrow.counterclockwise")
                        }
                    }
                }
                .padding(16)
                .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(palette.border, lineWidth: 1)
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
                                    .foregroundStyle(check.isPassing ? palette.statusSuccess : palette.statusError)
                            }
                        }
                    }
                    .padding(16)
                    .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(palette.border, lineWidth: 1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .background(palette.windowBackground)
        .onAppear {
            refreshDraftsAndChecks()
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

    private var selectedVersionBinding: Binding<IndexTTSVersion> {
        Binding(
            get: { store.backendSettings.selectedVersion },
            set: { version in
                store.selectBackendVersion(version)
                refreshDraftsAndChecks()
            }
        )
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
        refreshDraftsAndChecks()
    }

    private func saveDraftModelDirectory() {
        store.updateBackendModelDirectoryPath(draftModelDirectoryPath)
        refreshDraftsAndChecks()
    }

    private func refreshDraftsAndChecks() {
        draftRootPath = store.backendSettings.indexTTSRootPath
        draftModelDirectoryPath = store.backendSettings.modelDirectoryPath ?? ""
        checks = store.backendSettingsChecks()
    }
}
