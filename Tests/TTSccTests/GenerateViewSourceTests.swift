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

    func testGenerateViewDoesNotRenderWorkspacePageActions() throws {
        let source = try generateViewSource()

        XCTAssertFalse(
            source.contains("pageActions"),
            "Edit segment and top-level export actions belong in the workspace title header, not inside GenerateView content."
        )
        XCTAssertFalse(
            source.contains("Label(\"编辑分段\", systemImage: \"text.badge.plus\")"),
            "GenerateView should not keep a second edit-segment button after the action moves to the workspace header."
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

    func testGenerationProgressRemovesSegmentPreviewAndInlineSynthesisPrompt() throws {
        let source = try generationProgressViewSource()

        XCTAssertFalse(
            source.contains("Text(\"当前分段\")"),
            "Generation progress should no longer show the current segment preview."
        )
        XCTAssertFalse(
            source.contains("合成音频已生成"),
            "Synthesis status belongs in the generated-audio area, not the progress module."
        )
    }

    func testGeneratedAudioAreaIncludesSynthesisStatusModule() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("synthesisStatusModule"),
            "GenerateView should render synthesis status under the generated audio list."
        )
        XCTAssertTrue(
            source.contains("Text(\"合成状态\")"),
            "The synthesis status module should have a concise title."
        )
        XCTAssertTrue(
            source.contains("Text(synthesisStatusText)"),
            "The synthesis status module should show whether audio is synthesized."
        )
    }

    func testGeneratedAudioRowsRenderWaveformBesideTextEditor() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("private var textAndWaveformRow"),
            "Generated audio rows should place the waveform beside the text editor."
        )
        XCTAssertTrue(
            source.contains("AudioWaveformView("),
            "Generated audio rows should render cached waveform data."
        )
        XCTAssertTrue(
            source.contains("isEnabled: canUseAudio"),
            "Rows without generated audio should keep a disabled gray waveform placeholder."
        )
    }

    func testGeneratedAudioWaveformSupportsClickToPlayAndProgress() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("playFromWaveform: { progress in"),
            "Generated audio rows should pass waveform click progress back to playback."
        )
        XCTAssertTrue(
            source.contains("progress: playbackProgress"),
            "Waveform rendering should receive the current playback progress."
        )
        XCTAssertTrue(
            source.contains(".gesture(DragGesture(minimumDistance: 0)"),
            "Waveform should support click-to-play by reading the clicked x position."
        )
    }

    func testGeneratedAudioPlayButtonCanShowPauseState() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("Image(systemName: isPlaying ? \"pause.fill\" : \"play.fill\")"),
            "Generated audio rows should turn the original play button into a pause button while the row is playing."
        )
        XCTAssertTrue(
            source.contains(".help(isPlaying ? \"暂停\" : \"试听\")"),
            "The play button help text should match the current play or pause action."
        )
    }

    func testGeneratedAudioPlaybackReusesCurrentAudioBeforeCreatingSound() throws {
        let source = try generateViewSource()
        guard let toggleRange = source.range(of: "private func togglePlayback") else {
            return XCTFail("GenerateView should keep generated audio playback in a local toggle helper.")
        }
        let suffix = String(source[toggleRange.lowerBound...])
        let end = suffix.range(of: "private func playFromWaveform")?.lowerBound ?? suffix.endIndex
        let toggleSource = String(suffix[..<end])

        guard let reuseRange = toggleSource.range(of: "playbackController.toggleCurrent(id: audio.id)") else {
            return XCTFail("Generated audio playback should try reusing the current audio instance first.")
        }
        guard let creationRange = toggleSource.range(of: "NSSound(contentsOfFile: audioPath, byReference: true)") else {
            return XCTFail("Generated audio playback should still create NSSound when no current instance exists.")
        }

        XCTAssertLessThan(
            reuseRange.lowerBound,
            creationRange.lowerBound,
            "Generated audio playback should avoid constructing a replacement NSSound when the current audio ID can be toggled."
        )
    }

    func testGeneratedAudioWaveformUsesGrayProgressWithoutPlayheadLine() throws {
        let source = try audioWaveformViewSource()

        XCTAssertTrue(
            source.contains("Color.secondary.opacity(0.24)"),
            "Waveform bars should default to a gray base color instead of the app accent color."
        )
        XCTAssertTrue(
            source.contains("Color.secondary.opacity(0.48)"),
            "Waveform playback progress should use a stronger gray fill."
        )
        XCTAssertFalse(
            source.contains("Color.accentColor"),
            "Waveform rendering should not use the app accent color by default."
        )
        XCTAssertFalse(
            source.contains("playhead"),
            "Waveform progress should not draw a separate vertical playhead line."
        )
    }

    func testResetParametersSitsOnParameterTabRow() throws {
        let source = try generateViewSource()

        guard let tabsRange = source.range(of: "private var parameterTabRow") else {
            return XCTFail("GenerateView should extract the common/advanced tab row so reset parameters lives with it.")
        }
        let suffix = String(source[tabsRange.lowerBound...])
        let rowEnd = suffix.range(of: "private var commonGenerationSettings")?.lowerBound ?? suffix.endIndex
        let rowSource = String(suffix[..<rowEnd])

        XCTAssertTrue(
            rowSource.contains("Label(\"重置参数\", systemImage: \"arrow.counterclockwise\")"),
            "Reset parameters should sit on the same row as the common/advanced tabs."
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

    private func generationProgressViewSource() throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc/Views/GenerationProgressView.swift")
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }

    private func audioWaveformViewSource() throws -> String {
        let source = try generateViewSource()
        guard let start = source.range(of: "private struct AudioWaveformView") else {
            throw NSError(domain: "GenerateViewSourceTests", code: 1)
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "private struct AdvancedGenerationSettingsView")?.lowerBound ?? suffix.endIndex
        return String(suffix[..<end])
    }
}
