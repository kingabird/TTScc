import SwiftUI
import AppKit
import Observation

@main
struct TTSccApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("appearanceTheme") private var appearanceThemeRawValue = AppTheme.nativeTeal.rawValue
    @AppStorage(AppAppearanceMode.defaultsKey) private var selectedAppearanceMode = AppAppearanceMode.system
    @State private var store = TaskStore()
    @State private var navigation = AppNavigationStore()

    var body: some Scene {
        Window("TTScc", id: AppWindowID.workspace) {
            ContentView(store: store, navigation: navigation)
                .modifier(themeModifier)
        }
        .defaultSize(width: 1100, height: 760)
        .commands {
            AppCommands(store: store, navigation: navigation)
        }

        Window("TTScc", id: AppWindowID.launcher) {
            LauncherWindowView(store: store, navigation: navigation)
                .modifier(themeModifier)
        }
        .defaultSize(width: 820, height: 620)
    }

    private var themeModifier: AppThemeModifier {
        AppThemeModifier(
            theme: AppTheme(rawValue: appearanceThemeRawValue) ?? .nativeTeal,
            appearanceMode: selectedAppearanceMode,
            setTheme: { appearanceThemeRawValue = $0.rawValue },
            setAppearanceMode: setAppearanceMode
        )
    }

    private func setAppearanceMode(_ mode: AppAppearanceMode) {
        selectedAppearanceMode = mode
        appDelegate.applyAppearanceMode(mode)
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

    func applicationWillFinishLaunching(_ notification: Notification) {
        let savedMode = UserDefaults.standard.string(forKey: AppAppearanceMode.defaultsKey)
            .flatMap(AppAppearanceMode.init(rawValue:))
        applyAppearanceMode(savedMode ?? .system)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applyAppearanceMode(_ mode: AppAppearanceMode) {
        NSApp.appearance = mode.appKitAppearance
    }
}
