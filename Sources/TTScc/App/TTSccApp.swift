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
        Window("TTScc", id: AppWindowID.workspace) {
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
            AppCommands(store: store, navigation: navigation)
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
}

@Observable
final class AppNavigationStore {
    var request: AppNavigationRequest?
    var requestCounter = 0

    func show(_ request: AppNavigationRequest, openWorkspace: () -> Void) {
        self.request = request
        requestCounter += 1
        // Commands must work even when no ContentView is currently mounted.
        openWorkspace()
    }

    func request(after handledCounter: Int) -> AppNavigationRequest? {
        requestCounter > handledCounter ? request : nil
    }

    func didOpenProjectFromLauncher(openWorkspace: () -> Void) {
        show(.projectOpenedFromLauncher, openWorkspace: openWorkspace)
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
    static let workspace = "workspace"
    static let launcher = "launcher"
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
