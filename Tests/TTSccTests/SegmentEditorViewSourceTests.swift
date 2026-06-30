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
