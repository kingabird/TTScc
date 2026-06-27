import XCTest

final class GenerateViewSourceTests: XCTestCase {
    func testGenerateViewDoesNotUseSwiftUIMenuControls() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/GenerateView.swift")
        let source = try String(contentsOf: sourceURL, encoding: .utf8)

        XCTAssertFalse(
            source.contains("Menu {"),
            "GenerateView must avoid SwiftUI Menu because TTScc hang reports repeatedly stop in AppKitPopUpAdaptor while refreshing this screen."
        )
        XCTAssertFalse(
            source.contains(".menuStyle("),
            "GenerateView should not style Menu controls because the generation screen avoids SwiftUI Menu entirely."
        )
    }

    func testGenerateViewUsesPopoverActionsInsteadOfInlineActionClusters() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/GenerateView.swift")
        let source = try String(contentsOf: sourceURL, encoding: .utf8)

        XCTAssertTrue(
            source.contains("private struct ActionPopoverButton"),
            "GenerateView should expose compact dropdown-like actions through a local Popover component, not SwiftUI Menu."
        )
        XCTAssertTrue(
            source.contains(".popover(isPresented:"),
            "GenerateView action dropdowns should use Popover so they avoid AppKitPopUpAdaptor."
        )
    }

    func testActionPopoverTriggerStaysClickableWhenAllItemsAreDisabled() throws {
        let source = try generateViewSource()

        XCTAssertFalse(
            source.contains("items.allSatisfy(\\.isDisabled)"),
            "The popover trigger must still open when all current actions are disabled so users can see why export actions are unavailable."
        )
        XCTAssertFalse(
            source.contains(".disabled(isDisabled)\n        .popover"),
            "The popover trigger itself should not be disabled; disabled state belongs to individual action rows."
        )
    }

    func testActionPopoverRowsHaveHoverFeedback() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("private struct ActionPopoverRow"),
            "Popover action rows should be their own view so each row can track hover state."
        )
        XCTAssertTrue(
            source.contains(".onHover { isHovered = $0 }"),
            "Popover action rows should visually respond to pointer hover."
        )
    }

    func testVoicePresetSecondaryActionsUsePopover() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("title: \"音色操作\""),
            "Voice preset selection and clearing should be grouped behind a popover action button."
        )
        XCTAssertTrue(
            source.contains("id: \"select-voice-preset\""),
            "The voice action popover should include selecting a voice preset."
        )
        XCTAssertTrue(
            source.contains("id: \"clear-selected-voice\""),
            "The voice action popover should include clearing the selected voice preset."
        )
    }

    func testParameterTabsUseIntrinsicLeftAlignedSegmentedPicker() throws {
        let source = try generateViewSource()

        XCTAssertFalse(
            source.contains(".frame(width: 240)"),
            "The common/advanced segmented picker should not use a fixed width that centers the control away from the leading edge."
        )
        XCTAssertTrue(
            source.contains(".fixedSize(horizontal: true, vertical: false)"),
            "The common/advanced segmented picker should keep its intrinsic width so it aligns with the leading edge."
        )
    }

    private func generateViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/GenerateView.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }
}
