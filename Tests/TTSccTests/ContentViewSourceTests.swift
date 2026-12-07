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
            source.contains("ProjectWorkspaceTitle(store: store)"),
            "The workspace should render project title in the window toolbar."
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

    func testEmptyStartupSelectsLauncherSectionBasedOnBackendConfiguration() throws {
        let source = try contentViewSource()

        XCTAssertTrue(
            source.contains("selectedSection = store.backendSettings.isConfigured ? .importText : .backendSettings"),
            "Without a project, configured users should start importing; new users should configure the backend."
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
            source.contains("struct ProjectWorkspaceTitle"),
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

    func testWorkspaceUsesNativeTitleAndToolbarActions() throws {
        let source = try contentViewSource()
        XCTAssertTrue(source.contains(".navigationTitle(projectTitle)"))
        XCTAssertFalse(source.contains(".navigationSubtitle("))
        XCTAssertTrue(source.contains("ToolbarItemGroup(placement: .primaryAction)"))
        XCTAssertFalse(source.contains("ToolbarItem(placement: .principal)"))
        XCTAssertFalse(source.contains("WindowDragGesture()"))
        XCTAssertFalse(source.contains(".safeAreaInset(edge: .top, spacing: 0)"))
    }

    func testGenerateStepUsesSystemSidebarForParameters() throws {
        let workspaceSource = try sourceFile("Sources/TTScc/Views/ContentView.swift")
        let workflowSource = try sourceFile("Sources/TTScc/Views/ProjectWorkflowView.swift")
        let sidebarSource = try sourceFile("Sources/TTScc/Views/GenerationParameterSidebarView.swift")

        XCTAssertTrue(
            workflowSource.contains("NavigationSplitView(columnVisibility: $sidebarVisibility) {\n            GenerationParameterSidebarView(store: store)"),
            "The generation step should use a system split-view sidebar instead of a manual content column."
        )
        XCTAssertFalse(
            workspaceSource.contains("toggleSystemSidebar"),
            "The workspace should rely on the split view's own toggle."
        )
        XCTAssertFalse(
            sidebarSource.contains(".background(palette.sidebarBackground)"),
            "The system sidebar should draw its own background."
        )
        for override in [".navigationSplitViewColumnWidth", ".navigationSplitViewStyle", ".toolbarBackground"] {
            XCTAssertFalse(workflowSource.contains(override), "The split view should use native defaults: \(override)")
        }
        let header = try XCTUnwrap(sidebarSource.range(of: "generationParameterHeader"))
        let scroll = try XCTUnwrap(sidebarSource.range(of: "ScrollView {"))
        XCTAssertLessThan(header.lowerBound, scroll.lowerBound, "The sidebar heading should stay above the scrolling controls.")
        XCTAssertFalse(sidebarSource.contains("store.refreshVoicePresets()"), "Expanding the sidebar should use the loaded voice presets.")
    }

    func testLauncherSidebarIncludesAppearanceSettings() throws {
        let source = try contentViewSource()

        XCTAssertTrue(source.contains("case appearance"))
        XCTAssertTrue(source.contains("AppearanceSettingsView()"))
        XCTAssertTrue(source.contains("\"外观\""))
        XCTAssertTrue(source.contains("\"circle.lefthalf.filled\""))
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
