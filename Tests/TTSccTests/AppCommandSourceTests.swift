import XCTest

final class AppCommandSourceTests: XCTestCase {
    func testAppDefinesSimplifiedProjectMenuCommands() throws {
        let source = try appSource()

        XCTAssertTrue(source.contains("Button(\"新建\")"))
        XCTAssertTrue(source.contains("Button(\"打开\")"))
        XCTAssertTrue(source.contains("Menu(\"最近项目\")"))
        XCTAssertTrue(source.contains("Button(\"后端设置\")"))
        XCTAssertTrue(source.contains("Menu(\"导出\")"))
        XCTAssertFalse(source.contains("Button(\"导入\")"))
    }

    func testAppMenuIncludesAudioExportCommands() throws {
        let source = try appSource()

        XCTAssertTrue(
            source.contains("Button(\"导出合成\")"),
            "The File menu should expose exporting the final combined audio."
        )
        XCTAssertTrue(
            source.contains("Button(\"导出所选\")"),
            "The File menu should expose exporting selected generated segment audio."
        )
        XCTAssertTrue(
            source.contains("Button(\"导出全部\")"),
            "The File menu should expose exporting all generated segment audio."
        )
        XCTAssertTrue(
            source.contains("AudioExportActions.exportFinalAudio"),
            "Menu export commands should reuse shared export actions."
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

    private func appSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/App/TTSccApp.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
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
