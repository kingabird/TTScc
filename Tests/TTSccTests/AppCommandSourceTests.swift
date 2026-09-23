import XCTest

final class AppCommandSourceTests: XCTestCase {
    func testAppDefinesSimplifiedProjectMenuCommands() throws {
        let source = try appSource()

        XCTAssertTrue(source.contains("Button(\"新建\")"))
        XCTAssertTrue(source.contains("Button(\"打开\")"))
        XCTAssertTrue(source.contains("Menu(\"最近项目\")"))
        XCTAssertTrue(source.contains("Button(\"后端设置\")"))
        XCTAssertFalse(source.contains("Menu(\"导出\")"))
        XCTAssertFalse(source.contains("Button(\"导入\")"))
    }

    func testAppMenuIncludesAudioExportCommands() throws {
        let source = try appSource()

        XCTAssertTrue(
            source.contains("Button(\"导出合成音频\")"),
            "The File menu should expose exporting the final combined audio."
        )
        XCTAssertTrue(
            source.contains("Button(\"导出所选音频\")"),
            "The File menu should expose exporting selected generated segment audio."
        )
        XCTAssertTrue(
            source.contains("Button(\"导出全部音频\")"),
            "The File menu should expose exporting all generated segment audio."
        )
        XCTAssertTrue(
            source.contains("AudioExportActions.exportFinalAudio"),
            "Menu export commands should reuse shared export actions."
        )
        XCTAssertTrue(
            source.contains("Button(\"导出所选文稿\")"),
            "The File menu should expose selected transcript export at the top level."
        )
    }

    func testProjectEntrypointsStayInFileMenuInsteadOfSeparateProjectMenu() throws {
        let source = try appSource()

        XCTAssertTrue(
            source.contains("CommandGroup(replacing: .newItem)"),
            "Project entry commands should live in the standard File menu command group."
        )
        XCTAssertFalse(
            source.contains("CommandMenu(\"项目\")"),
            "The simplified menu should not hide Open, Recent Projects, or Backend Settings in a separate Project menu."
        )
    }

    func testAppCommandsRouteThroughSharedNavigationStore() throws {
        let appSource = try appSource()
        let contentSource = try contentViewSource()

        XCTAssertTrue(
            appSource.contains("@State private var navigation = AppNavigationStore()"),
            "App commands should share a navigation object with ContentView."
        )
        XCTAssertTrue(
            appSource.contains("ContentView(store: store, navigation: navigation)"),
            "ContentView should receive the shared navigation object."
        )
        XCTAssertTrue(
            contentSource.contains("handleNavigationRequest"),
            "ContentView should own the actual screen transition and confirmation behavior."
        )
    }

    func testCommandsExplicitlyOpenTheSingleWorkspaceWindow() throws {
        let source = try appSource()

        XCTAssertTrue(source.contains("Window(\"TTScc\", id: AppWindowID.workspace)"))
        XCTAssertTrue(source.contains("struct AppCommands: Commands"))
        XCTAssertTrue(source.contains("navigation.show(request) {"))
        XCTAssertTrue(source.contains("openWindow(id: AppWindowID.workspace)"))
        for request in [".newProject", ".openProjects", ".backendSettings", ".openProject(project.id)"] {
            XCTAssertTrue(source.contains("navigate(to: \(request))"))
        }
    }

    func testLauncherWindowTitleUsesAppNameOnly() throws {
        let source = try appSource()

        XCTAssertTrue(
            source.contains("Window(\"TTScc\", id: AppWindowID.launcher)"),
            "The launcher window title should use only the app name."
        )
        XCTAssertFalse(
            source.contains("TTScc 入口"),
            "The visible launcher window title should not include the extra entry suffix."
        )
    }

    func testMainWorkspaceWindowHidesNativeTitleTextWithoutExtendingSidebarIntoTitlebar() throws {
        let appSource = try appSource()
        let contentSource = try contentViewSource()

        XCTAssertFalse(
            appSource.contains(".windowStyle(.hiddenTitleBar)"),
            "The main workspace window should not use hiddenTitleBar because it lets the split-view sidebar extend behind the traffic-light controls."
        )
        XCTAssertTrue(
            contentSource.contains("window?.titleVisibility = .hidden"),
            "The main workspace window should hide only the native title text while keeping the system titlebar layout."
        )
        XCTAssertTrue(
            contentSource.contains(".toolbar(removing: .title)"),
            "The main workspace window should ask SwiftUI to remove the visible native title instead of relying only on an AppKit callback."
        )
        XCTAssertTrue(
            contentSource.contains(".toolbar(removing: .sidebarToggle)"),
            "The main workspace window should remove the default system sidebar toggle so only the app-positioned toggle remains visible."
        )
        XCTAssertTrue(
            contentSource.contains("window?.toolbarStyle = usesWorkspaceChrome ? .unified : .unifiedCompact"),
            "The main workspace window should use a taller unified toolbar while keeping launcher chrome compact."
        )
        XCTAssertTrue(
            contentSource.contains(".frame(minHeight: 30)"),
            "The workspace toolbar title should reserve enough vertical space for the taller titlebar."
        )
        XCTAssertTrue(
            contentSource.contains("window?.styleMask.remove(.fullSizeContentView)"),
            "The main workspace window should explicitly keep content below the titlebar instead of extending the split view into it."
        )
        XCTAssertTrue(
            contentSource.contains("window?.titlebarAppearsTransparent = true"),
            "The main workspace window should make the titlebar background transparent so it does not draw a visible boundary above the content."
        )
        XCTAssertFalse(
            contentSource.contains("removeSystemSidebarToggle"),
            "The workspace should remove the system sidebar toggle through SwiftUI on the split-view sidebar content instead of deleting it after SwiftUI inserts it."
        )
    }

    func testAppPersistsAndInjectsThemePreferences() throws {
        let source = try appSource()

        XCTAssertTrue(source.contains("@AppStorage(\"appearanceTheme\")"))
        XCTAssertTrue(source.contains("@AppStorage(\"appearanceMode\")"))
        XCTAssertTrue(source.contains("ThemePalette.palette("))
        XCTAssertTrue(source.contains(".environment(\\.themePalette, resolvedPalette)"))
        XCTAssertTrue(source.contains(".environment(\\.appTheme, selectedTheme)"))
        XCTAssertTrue(source.contains(".environment(\\.appAppearanceMode, selectedAppearanceMode)"))
        XCTAssertTrue(source.contains(".environment(\\.setAppTheme"))
        XCTAssertTrue(source.contains(".environment(\\.setAppAppearanceMode"))
        XCTAssertTrue(source.contains(".preferredColorScheme(selectedAppearanceMode.preferredColorScheme)"))
    }

    func testAppAppliesThemeAccentTintToRootWindows() throws {
        let source = try appSource()

        XCTAssertEqual(
            source.components(separatedBy: ".tint(resolvedPalette.accent)").count - 1,
            2,
            "Both the main workspace and launcher windows should pass the active theme accent to native controls."
        )
    }

    private func appSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try ["Sources/TTScc/App/TTSccApp.swift", "Sources/TTScc/App/AppCommands.swift"]
            .map { try String(contentsOf: packageRoot.appendingPathComponent($0), encoding: .utf8) }
            .joined(separator: "\n")
    }

    private func contentViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try [
            "Sources/TTScc/Views/ContentView.swift",
            "Sources/TTScc/Views/ProjectWorkflowView.swift",
            "Sources/TTScc/Views/ProjectWorkspaceToolbar.swift",
            "Sources/TTScc/Views/WindowAccessor.swift"
        ]
        .map { relativePath in
            let sourceURL = packageRoot.appendingPathComponent(relativePath)
            return try String(contentsOf: sourceURL, encoding: .utf8)
        }
        .joined(separator: "\n")
    }
}
