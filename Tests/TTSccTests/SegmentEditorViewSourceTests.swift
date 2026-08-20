import XCTest

final class SegmentEditorViewSourceTests: XCTestCase {
    func testHeaderDoesNotExposeTopRightAddSegmentButton() throws {
        let source = try segmentEditorViewSource()
        guard let headerStart = source.range(of: "HStack(alignment: .firstTextBaseline)") else {
            return XCTFail("SegmentEditorView should keep a header row for the edit title.")
        }
        let suffix = String(source[headerStart.lowerBound...])
        let headerEnd = suffix.range(of: "if store.segments.isEmpty")?.lowerBound ?? suffix.endIndex
        let headerSource = String(suffix[..<headerEnd])

        XCTAssertFalse(
            headerSource.contains("store.addSegment(after: nil)"),
            "The edit-segment header should not keep the top-right add segment action."
        )
        XCTAssertFalse(
            headerSource.contains("Label(\"新增分段\", systemImage: \"plus\")"),
            "The edit-segment header should not show the top-right add segment button."
        )
    }

    func testSegmentEditorDoesNotKeepLegacyPreviousButtonSwitch() throws {
        let source = try segmentEditorViewSource()

        XCTAssertFalse(
            source.contains("showsPreviousButton"),
            "SegmentEditorView should not keep the old optional previous button."
        )
        XCTAssertFalse(
            source.contains("Text(\"上一步\")"),
            "SegmentEditorView should not show the old import-step previous button."
        )
        XCTAssertFalse(
            source.contains("store.selectedStep = .import"),
            "SegmentEditorView should no longer navigate back to the import step from the workspace flow."
        )
    }

    func testSegmentRowHoverOnlyChangesOuterBorder() throws {
        let source = try segmentEditorViewSource()

        XCTAssertFalse(
            source.contains(".fill(isHovered ?"),
            "Segment rows should not change their card background on hover."
        )
        XCTAssertFalse(
            source.contains(".opacity(isHovered ?"),
            "Segment rows should not change action opacity on hover."
        )
        XCTAssertTrue(
            source.contains(".stroke(isHovered ? palette.borderStrong : palette.border, lineWidth: 1)"),
            "Segment rows should keep hover feedback limited to the outer border through theme tokens."
        )
    }

    func testSegmentEditorUsesThemePaletteForCards() throws {
        let source = try segmentEditorViewSource()

        XCTAssertTrue(source.contains("@Environment(\\.themePalette) private var palette"))
        XCTAssertTrue(source.contains("palette.surface"))
        XCTAssertTrue(source.contains("palette.border"))
        XCTAssertTrue(source.contains("palette.accent"))
        XCTAssertTrue(source.contains("palette.statusWarning"))
    }

    private func segmentEditorViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/SegmentEditorView.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }
}
