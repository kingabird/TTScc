import XCTest

final class ImportViewSourceTests: XCTestCase {
    func testImportDraftViewKeepsTextAndSplitSettingsInLocalState() throws {
        let source = try importViewSource()

        XCTAssertTrue(
            source.contains("struct ImportDraftView"),
            "The launcher import page should use a dedicated draft view before a project is created."
        )
        XCTAssertTrue(
            source.contains("@State private var draftSourceText = \"\""),
            "Draft import text should live in local view state, not in TaskStore."
        )
        XCTAssertTrue(
            source.contains("@State private var draftSplitSettings = SplitSettings()"),
            "Draft split settings should live in local view state until the user clicks Next."
        )
    }

    func testImportDraftViewCreatesProjectOnlyFromNextAction() throws {
        let source = try importViewSource()

        XCTAssertTrue(
            source.contains("store.createProjectFromImportedText(draftSourceText, splitSettings: draftSplitSettings)"),
            "The draft import page should create the project only when the user proceeds to the next step."
        )
        XCTAssertFalse(
            source.contains(".onChange(of: draftSourceText)"),
            "Draft text changes should not trigger project persistence."
        )
    }

    func testImportDraftConfirmsOnlyPotentiallyLostWorkAndKeepsSaveErrorsVisible() throws {
        let source = try importViewSource()

        XCTAssertTrue(source.contains("if store.requiresConfirmationBeforeImport {"))
        XCTAssertFalse(source.contains("if store.hasCurrentProjectContent {"))
        XCTAssertTrue(source.contains("guard store.createProjectFromImportedText"))
        XCTAssertTrue(source.contains("phaseErrorMessage: creationError"))
    }

    func testFileDropZoneHasExtraTopSpacingInImportForm() throws {
        let source = try importViewSource()

        XCTAssertTrue(
            source.contains(".padding(.top, 12)"),
            "The import file drop zone should sit slightly lower on the page."
        )
    }

    func testImportViewUsesThemePaletteForPrimarySurfaces() throws {
        let source = try importViewSource()

        XCTAssertTrue(source.contains("@Environment(\\.themePalette) private var palette"))
        XCTAssertTrue(source.contains("palette.surface"))
        XCTAssertTrue(source.contains("palette.border"))
        XCTAssertTrue(source.contains("palette.accent"))
        XCTAssertTrue(source.contains("palette.statusError"))
    }

    private func importViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/ImportView.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }
}
