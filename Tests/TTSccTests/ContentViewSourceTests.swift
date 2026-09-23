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
            source.contains("ProjectWorkspaceToolbarTitle(store: store)"),
            "The workspace should render project title and status in the window toolbar."
        )
        XCTAssertFalse(
            source.contains("showsProjectHeader"),
            "ProjectWorkflowView should not keep the old embedded header switch now that the workspace header lives in the window toolbar."
        )
        XCTAssertFalse(
            source.contains("showsSegmentBackButton"),
            "ProjectWorkflowView should not keep the old segment-back-button switch now that the edit page no longer returns to import."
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
            source.contains("navigation.didOpenProjectFromLauncher {"),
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

    func testLauncherOpensWorkspaceBeforeClosingItself() throws {
        let source = try sourceFile("Sources/TTScc/Views/LauncherWindowView.swift")
        let open = try XCTUnwrap(source.range(of: "openWindow(id: AppWindowID.workspace)"))
        let close = try XCTUnwrap(source.range(of: "closeWindow?()"))
        XCTAssertLessThan(open.lowerBound, close.lowerBound)
    }

    func testReopenedWorkspacePreservesLiveProjectAndHandlesPendingNavigation() throws {
        let source = try sourceFile("Sources/TTScc/Views/ContentView.swift")
        let startup = try sourceSection(in: source, from: ".onAppear {", to: ".onChange(of: selectedSection)")
        XCTAssertTrue(startup.contains("if store.hasCurrentProjectContent"))
        XCTAssertTrue(startup.contains("else if navigation.request == nil && !openLastProjectIfAvailable()"))
        XCTAssertTrue(startup.contains("handleNavigationRequest()"))
        XCTAssertTrue(source.contains("navigation.request(after: handledNavigationCounter)"))
    }

    func testWorkspaceToolbarOwnsGeneratePageActions() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("struct ProjectWorkspaceToolbarTitle"),
            "The workspace should keep its project title in the window toolbar."
        )
        XCTAssertTrue(
            source.contains("Label(\"编辑分段\", systemImage: \"text.badge.plus\")"),
            "The generate-page edit action should live in the workspace window toolbar."
        )
        XCTAssertTrue(
            source.contains("WorkspaceExportButton"),
            "The generate-page export action should live in the workspace window toolbar."
        )
        XCTAssertTrue(
            source.contains("AudioExportActions.exportFinalAudio"),
            "The window toolbar export menu should reuse shared export actions."
        )
        XCTAssertTrue(
            source.contains("TextDocumentExportActions.exportSelectedTranscript"),
            "The window toolbar export menu should include selected transcript export."
        )
    }

    func testWorkspaceHeaderUsesWindowToolbarInsteadOfContentInset() throws {
        let source = try contentViewSource()
        let workspaceContentSource = try sourceSection(
            in: source,
            from: "private var workspaceContent",
            to: "private var hasGeneratableSegments"
        )

        XCTAssertTrue(
            source.contains(".toolbar {"),
            "The workspace title and actions should use the macOS window toolbar so they sit with the window controls."
        )
        XCTAssertTrue(
            source.contains("ToolbarItem(placement: .principal)"),
            "The project title should sit centered in the window toolbar."
        )
        XCTAssertTrue(
            source.contains("ToolbarItem(placement: .navigation)"),
            "The workspace should place its sidebar toggle in the leading titlebar area next to the traffic-light controls."
        )
        XCTAssertTrue(
            source.contains("Label(\"显示/隐藏参数栏\", systemImage: \"sidebar.left\")"),
            "The generation parameter sidebar should use a single app-positioned toggle with the standard sidebar icon."
        )
        XCTAssertTrue(
            source.contains("ToolbarItemGroup(placement: .primaryAction)"),
            "The edit and export buttons should sit in the trailing titlebar action area."
        )
        XCTAssertFalse(
            source.contains(".safeAreaInset(edge: .top, spacing: 0)"),
            "The workspace title bar should not be simulated as content inset below the window controls."
        )
        XCTAssertTrue(
            source.contains("ProjectWorkflowView(store: store)"),
            "The workspace body should use a plain project workflow without legacy header or segment-back-button flags."
        )
        XCTAssertTrue(
            workspaceContentSource.contains(".sharedBackgroundVisibility(.hidden)"),
            "The centered toolbar title should hide the system shared toolbar-item background while keeping the titlebar height unchanged."
        )
        XCTAssertFalse(
            source.contains("showsProjectHeader"),
            "The workspace body should not preserve the old embedded project header option."
        )
        XCTAssertFalse(
            source.contains("showsSegmentBackButton"),
            "The workspace body should not preserve the old segment back button option."
        )
    }

    func testWorkspaceToolbarTitleRemainsDraggable() throws {
        let source = try contentViewSource()
        let toolbarTitleSource = try sourceSection(
            in: source,
            from: "struct ProjectWorkspaceToolbarTitle",
            to: "struct ProjectWorkspaceToolbarActions"
        )

        XCTAssertTrue(
            toolbarTitleSource.contains("WindowDragGesture()"),
            "The custom project title/status toolbar item should remain a drag region for moving the window."
        )
        XCTAssertTrue(
            toolbarTitleSource.contains(".allowsWindowActivationEvents(true)"),
            "Clicking and dragging the custom title/status toolbar item should activate and move a background window."
        )
    }

    func testGenerateStepUsesSystemSidebarForParameters() throws {
        let source = try contentViewSource()
        let workspaceViewSource = try sourceSection(
            in: source,
            from: "private var workspaceView",
            to: "private var workspaceContent"
        )
        let projectWorkflowSource = try sourceSection(
            in: source,
            from: "struct ProjectWorkflowView",
            to: "struct ProjectWorkspaceToolbarTitle"
        )

        XCTAssertTrue(
            source.contains("NavigationSplitView {"),
            "The generation step should use a system split-view sidebar instead of a manual content column."
        )
        XCTAssertFalse(
            source.contains("NavigationSplitView(columnVisibility:"),
            "The titlebar button should not bypass the system sidebar animation by directly mutating column visibility."
        )
        XCTAssertTrue(
            source.contains("GenerationParameterSidebarView(store: store)"),
            "The left-side generation parameters should live in the split-view sidebar."
        )
        XCTAssertTrue(
            source.contains("NSApp.sendAction(#selector(NSSplitViewController.toggleSidebar(_:)), to: nil, from: nil)"),
            "The titlebar sidebar button should trigger the system sidebar toggle action so the split view keeps native behavior and animation."
        )
        XCTAssertFalse(
            workspaceViewSource.contains(".toolbar(removing: .sidebarToggle)"),
            "Removing the default sidebar toggle on the outer workspace view does not affect the inner NavigationSplitView that creates it."
        )
        XCTAssertTrue(
            projectWorkflowSource.contains(".toolbar(removing: .sidebarToggle)"),
            "The generation NavigationSplitView should remove its own default sidebar toggle so the custom leading toggle is not duplicated."
        )
        XCTAssertTrue(
            projectWorkflowSource.contains("""
            GenerationParameterSidebarView(store: store)
                            .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
                            .toolbar(removing: .sidebarToggle)
            """),
            "SwiftUI only removes the default split-view sidebar toggle when the removal is attached to the sidebar content view."
        )
        XCTAssertFalse(
            projectWorkflowSource.contains("""
            generationSplitView
                            .toolbar(removing: .sidebarToggle)
            """),
            "Wrapping the whole NavigationSplitView with toolbar removal can leave the inner system sidebar toggle visible at runtime."
        )
    }

    func testLauncherSidebarIncludesAppearanceSettings() throws {
        let source = try contentViewSource()

        XCTAssertTrue(source.contains("case appearance"))
        XCTAssertTrue(source.contains("AppearanceSettingsView()"))
        XCTAssertTrue(source.contains("\"外观\""))
        XCTAssertTrue(source.contains("\"paintpalette\""))
    }

    func testAppearanceSettingsViewOffersThemeAndModeControls() throws {
        let source = try sourceFile("Sources/TTScc/Views/AppearanceSettingsView.swift")

        XCTAssertTrue(source.contains("struct AppearanceSettingsView: View"))
        XCTAssertTrue(source.contains("ForEach(AppTheme.allCases)"))
        XCTAssertTrue(source.contains("Picker(\"模式\""))
        XCTAssertTrue(source.contains("ForEach(AppAppearanceMode.allCases)"))
        XCTAssertTrue(source.contains("Label(\"恢复默认\", systemImage: \"arrow.counterclockwise\")"))
    }

    func testLauncherAndBackendSettingsUseThemePalette() throws {
        let source = try contentViewSource()

        XCTAssertTrue(source.contains("@Environment(\\.themePalette) private var palette"))
        XCTAssertTrue(source.contains("palette.windowBackground"))
        XCTAssertTrue(source.contains("palette.surface"))
        XCTAssertTrue(source.contains("palette.border"))
        XCTAssertTrue(source.contains("palette.accent"))
        XCTAssertTrue(source.contains("palette.statusError"))
    }

    func testBackendSettingsOnlyOffersIndexTTS25WithoutVersionLanguageOrSpeedControls() throws {
        let source = try sourceFile("Sources/TTScc/Views/BackendSettingsView.swift")

        XCTAssertFalse(source.contains("Picker(\"版本\""))
        XCTAssertTrue(source.contains("IndexTTS 2.5 目录"))
        XCTAssertFalse(source.contains("Picker(\"语言\""))
        XCTAssertFalse(source.contains("Picker(\"速度\""))
    }

    private func contentViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try [
            "Sources/TTScc/Views/ContentView.swift",
            "Sources/TTScc/Views/LauncherWindowView.swift",
            "Sources/TTScc/Views/WindowAccessor.swift",
            "Sources/TTScc/Views/LauncherContentView.swift",
            "Sources/TTScc/Views/ProjectWorkflowView.swift",
            "Sources/TTScc/Views/ProjectWorkspaceToolbar.swift",
            "Sources/TTScc/Views/BackendSettingsView.swift",
            "Sources/TTScc/Views/ExistingProjectsView.swift"
        ]
        .map { relativePath in
            let sourceURL = packageRoot.appendingPathComponent(relativePath)
            return try String(contentsOf: sourceURL, encoding: .utf8)
        }
        .joined(separator: "\n")
    }

    private func sourceFile(_ path: String) throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: packageRoot.appendingPathComponent(path), encoding: .utf8)
    }

    private func sourceSection(in source: String, from startMarker: String, to endMarker: String) throws -> String {
        let start = try XCTUnwrap(source.range(of: startMarker)?.lowerBound)
        let end = try XCTUnwrap(source.range(of: endMarker, range: start..<source.endIndex)?.lowerBound)
        return String(source[start..<end])
    }
}
