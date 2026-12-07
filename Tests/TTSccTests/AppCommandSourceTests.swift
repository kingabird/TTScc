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

    func testMainWindowLeavesChromeToTheSystem() throws {
        let source = try appSource() + contentViewSource()
        for override in [
            ".windowStyle(.hiddenTitleBar)", "configureMainWindowChrome",
            "window.titleVisibility", "window.toolbarStyle", "window.styleMask",
            "window.titlebarAppearsTransparent", "window.titlebarSeparatorStyle",
            ".toolbar(removing: .title)"
        ] {
            XCTAssertFalse(source.contains(override), "Native window chrome must not be overridden: \(override)")
        }
    }

    func testAppAppliesStoredAppearanceOnLaunchAndWhenChanged() throws {
        let source = try appSource()

        XCTAssertTrue(source.contains("@AppStorage(\"appearanceTheme\")"))
        XCTAssertTrue(source.contains("@AppStorage(AppAppearanceMode.defaultsKey)"))
        XCTAssertTrue(source.contains("UserDefaults.standard.string(forKey: AppAppearanceMode.defaultsKey)"))
        XCTAssertTrue(source.contains("applyAppearanceMode(savedMode ?? .system)"))
        XCTAssertTrue(source.contains("appDelegate.applyAppearanceMode(mode)"))
        XCTAssertFalse(source.contains(".preferredColorScheme("))
    }

    func testBothWindowsUseTheSharedThemeModifier() throws {
        let source = try appSource()

        XCTAssertEqual(
            source.components(separatedBy: ".modifier(themeModifier)").count - 1,
            2,
            "Both the main workspace and launcher windows should resolve their palette and tint within the window."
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
