import SwiftUI

struct AppCommands: Commands {
    @Bindable var store: TaskStore
    @Bindable var navigation: AppNavigationStore
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("新建") {
                navigate(to: .newProject)
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("打开") {
                navigate(to: .openProjects)
            }
            .keyboardShortcut("o", modifiers: .command)

            Menu("最近项目") {
                if store.savedProjects.isEmpty {
                    Text("暂无项目")
                } else {
                    ForEach(store.savedProjects.prefix(10)) { project in
                        Button(project.title) {
                            navigate(to: .openProject(project.id))
                        }
                    }
                }
            }

            Divider()

            Button("后端设置") {
                navigate(to: .backendSettings)
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("导出合成音频") {
                AudioExportActions.exportFinalAudio(from: store) { message in
                    store.errorMessage = message
                }
            }
            .disabled(store.finalOutputPath == nil)

            Button("导出所选音频") {
                AudioExportActions.exportGeneratedAudios(from: store, includeAll: false) { message in
                    store.errorMessage = message
                }
            }
            .disabled(!hasSelectedGeneratedAudio)

            Button("导出全部音频") {
                AudioExportActions.exportGeneratedAudios(from: store, includeAll: true) { message in
                    store.errorMessage = message
                }
            }
            .disabled(!hasCompletedAudio)

            Button("导出所选文稿") {
                TextDocumentExportActions.exportSelectedTranscript(
                    from: store,
                    draftState: store.audioReviewDraftState
                ) { message in
                    store.errorMessage = message
                }
            }
            .disabled(!hasSelectedTranscript)
        }
    }

    private func navigate(to request: AppNavigationRequest) {
        navigation.show(request) {
            openWindow(id: AppWindowID.workspace)
        }
    }

    private var hasSelectedGeneratedAudio: Bool {
        store.generatedAudios.contains {
            $0.isSelected && $0.status == .completed && $0.audioPath != nil
        }
    }

    private var hasCompletedAudio: Bool {
        store.generatedAudios.contains { $0.status == .completed && $0.audioPath != nil }
    }

    private var hasSelectedTranscript: Bool {
        TextDocumentExportActions.hasSelectedTranscript(
            generatedAudios: store.generatedAudios,
            draftState: store.audioReviewDraftState
        )
    }
}
