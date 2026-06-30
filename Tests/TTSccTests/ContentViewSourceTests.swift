import XCTest

final class ContentViewSourceTests: XCTestCase {
    func testContentViewSeparatesLauncherAndWorkspaceModes() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("private enum RootContentMode"),
            "ContentView should explicitly switch between the sidebar launcher and the project workspace."
        )
        XCTAssertTrue(
            source.contains("case launcher"),
            "The root mode should include a launcher state."
        )
        XCTAssertTrue(
            source.contains("case workspace"),
            "The root mode should include a workspace state."
        )
    }

    func testLauncherUsesSidebarButWorkspaceUsesPlainProjectWorkflow() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("private var launcherView"),
            "The sidebar should be isolated to the launcher view."
        )
        XCTAssertTrue(
            source.contains("NavigationSplitView"),
            "The launcher should keep the existing sidebar entry surface."
        )
        XCTAssertTrue(
            source.contains("private var workspaceView"),
            "The active project workspace should be a separate surface."
        )
        XCTAssertTrue(
            source.contains("showsProjectHeader: true"),
            "The workspace should render project title and status in its own header."
        )
    }

    func testOpeningProjectCanAskBeforeClosingCurrentProject() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("pendingCommandOpenProject"),
            "Opening a project from the launcher should be able to pause for confirmation."
        )
        XCTAssertTrue(
            source.contains("关闭并打开"),
            "The confirmation should make clear that the current project will close before opening another one."
        )
    }

    func testContentViewRemembersLastOpenedProjectForStartup() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("@AppStorage(\"lastOpenedProjectID\")"),
            "ContentView should persist the last opened project ID for the next app launch."
        )
        XCTAssertTrue(
            source.contains("openLastProjectIfAvailable()"),
            "Startup should try to restore the last opened project when saved projects exist."
        )
        XCTAssertTrue(
            source.contains("rememberLastOpenedProject()"),
            "Creating or opening a workspace project should update the remembered project ID."
        )
    }

    func testEmptyStartupDefaultsToBackendSettingsLauncherSection() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("selectedSection = .backendSettings"),
            "When there is no project to restore, the launcher should start on backend settings."
        )
    }

    func testWorkspaceMenuEntrypointsOpenLauncherWindowWithoutReplacingWorkspace() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("@Environment(\\.openWindow)"),
            "Workspace menu entrypoints should open the dedicated launcher window from ContentView."
        )
        XCTAssertFalse(
            source.contains("presentedLauncherSheet"),
            "Workspace menu entrypoints should no longer use sheet state."
        )
        XCTAssertTrue(
            source.contains("presentLauncher(.newProject)"),
            "The New command should route to the import entry window when a workspace is open."
        )
        XCTAssertTrue(
            source.contains("presentLauncher(.openProjects)"),
            "The Open command should route to the project list entry window when a workspace is open."
        )
        XCTAssertTrue(
            source.contains("presentLauncher(.backendSettings)"),
            "Backend settings should open as a non-closing entry window when a workspace is open."
        )
    }

    func testLauncherWindowUsesFullSidebarLauncherAndNotifiesWorkspaceAfterProjectOpens() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("struct LauncherWindowView"),
            "The independent launcher window should be a dedicated view."
        )
        XCTAssertTrue(
            source.contains("LauncherContentView"),
            "The launcher window should show the same sidebar launcher page, not separate one-off pages."
        )
        XCTAssertTrue(
            source.contains("navigation.didOpenProjectFromLauncher()"),
            "Creating or opening a project from the launcher window should notify the main workspace to show the no-sidebar project view."
        )
        XCTAssertTrue(
            source.contains("NSViewRepresentable"),
            "The launcher window should bridge narrowly to the current AppKit window."
        )
        XCTAssertTrue(
            source.contains("window?.close()"),
            "Creating or opening a project from the launcher window should close that exact entry window instance."
        )
        XCTAssertFalse(
            source.contains("dismissWindow(id: AppWindowID.launcher)"),
            "The launcher window should not rely on scene-level dismissal for this current-window close."
        )
    }

    func testWorkspaceHeaderOwnsGeneratePageActions() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("private struct ProjectWorkspaceHeader"),
            "The workspace should keep its own title header."
        )
        XCTAssertTrue(
            source.contains("Label(\"编辑分段\", systemImage: \"text.badge.plus\")"),
            "The generate-page edit action should move into the workspace title header."
        )
        XCTAssertTrue(
            source.contains("WorkspaceExportButton"),
            "The generate-page export action should move into the workspace title header."
        )
        XCTAssertTrue(
            source.contains("AudioExportActions.exportFinalAudio"),
            "The title header export menu should reuse shared export actions."
        )
    }

    private func contentViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/ContentView.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }
}
