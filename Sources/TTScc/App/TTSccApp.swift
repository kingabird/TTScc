import SwiftUI
import AppKit
import Observation

@main
struct TTSccApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.colorScheme) private var systemColorScheme
    @AppStorage("appearanceTheme") private var appearanceThemeRawValue = AppTheme.nativeTeal.rawValue
    @AppStorage("appearanceMode") private var appearanceModeRawValue = AppAppearanceMode.system.rawValue
    @State private var store = TaskStore()
    @State private var navigation = AppNavigationStore()

    var body: some Scene {
        WindowGroup("TTScc") {
            ContentView(store: store, navigation: navigation)
                .frame(minWidth: 980, minHeight: 680)
                .environment(\.themePalette, resolvedPalette)
                .environment(\.appTheme, selectedTheme)
                .environment(\.appAppearanceMode, selectedAppearanceMode)
                .environment(\.setAppTheme, setTheme)
                .environment(\.setAppAppearanceMode, setAppearanceMode)
                .tint(resolvedPalette.accent)
                .preferredColorScheme(selectedAppearanceMode.preferredColorScheme)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建") {
                    navigation.show(.newProject)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("打开") {
                    navigation.show(.openProjects)
                }
                .keyboardShortcut("o", modifiers: .command)

                Menu("最近项目") {
                    if store.savedProjects.isEmpty {
                        Text("暂无项目")
                    } else {
                        ForEach(store.savedProjects.prefix(10)) { project in
                            Button(project.title) {
                                navigation.show(.openProject(project.id))
                            }
                        }
                    }
                }

                Divider()

                Button("后端设置") {
                    navigation.show(.backendSettings)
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

        Window("TTScc", id: AppWindowID.launcher) {
            LauncherWindowView(store: store, navigation: navigation)
                .frame(minWidth: 720, minHeight: 520)
                .environment(\.themePalette, resolvedPalette)
                .environment(\.appTheme, selectedTheme)
                .environment(\.appAppearanceMode, selectedAppearanceMode)
                .environment(\.setAppTheme, setTheme)
                .environment(\.setAppAppearanceMode, setAppearanceMode)
                .tint(resolvedPalette.accent)
                .preferredColorScheme(selectedAppearanceMode.preferredColorScheme)
        }
        .defaultSize(width: 820, height: 620)
    }

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: appearanceThemeRawValue) ?? .nativeTeal
    }

    private var selectedAppearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: appearanceModeRawValue) ?? .system
    }

    private var resolvedPalette: ThemePalette {
        ThemePalette.palette(
            theme: selectedTheme,
            appearanceMode: selectedAppearanceMode,
            systemColorScheme: systemColorScheme
        )
    }

    private func setTheme(_ theme: AppTheme) {
        appearanceThemeRawValue = theme.rawValue
    }

    private func setAppearanceMode(_ mode: AppAppearanceMode) {
        appearanceModeRawValue = mode.rawValue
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

@Observable
final class AppNavigationStore {
    var request: AppNavigationRequest?
    var requestCounter = 0

    func show(_ request: AppNavigationRequest) {
        self.request = request
        requestCounter += 1
    }

    func didOpenProjectFromLauncher() {
        show(.projectOpenedFromLauncher)
    }
}

enum AppNavigationRequest: Equatable {
    case newProject
    case openProjects
    case openProject(UUID)
    case backendSettings
    case projectOpenedFromLauncher
}

enum AppWindowID {
    static let launcher = "launcher"
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
