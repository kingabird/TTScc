import XCTest

final class GenerateViewSourceTests: XCTestCase {
    func testGenerateViewDoesNotUseSwiftUIMenuControls() throws {
        let source = try generationScreenSource()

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
        let source = try actionPopoverSource()

        XCTAssertTrue(
            source.contains("struct ActionPopoverButton"),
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
        let source = try actionPopoverSource()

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
        let source = try actionPopoverSource()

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
        let source = try generationParameterSidebarSource()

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

    func testVoicePresetCardUsesCompactActionCluster() throws {
        let source = try voicePresetPanelSource()

        XCTAssertFalse(
            source.contains("waveform.circle"),
            "The voice preset card should not keep a separate leading status icon."
        )
        XCTAssertFalse(
            source.contains("checkmark.circle.fill"),
            "The voice preset card should not keep a separate leading selected-state icon."
        )
        XCTAssertTrue(
            source.contains("private var voiceActionCluster"),
            "The voice preset card should group preview and secondary actions into one compact trailing control."
        )
        XCTAssertTrue(
            source.contains("Capsule()"),
            "The voice action cluster should read as one compact capsule instead of two separate loose buttons."
        )
        XCTAssertTrue(
            source.contains("Image(systemName: \"play.fill\")"),
            "The voice preview action should use a simple glyph inside the shared control cluster."
        )
        XCTAssertTrue(
            source.contains("systemImage: \"ellipsis\""),
            "The secondary voice action should use a simple glyph inside the shared control cluster."
        )
        XCTAssertTrue(
            source.contains("Divider()\n                .frame(height: 16)"),
            "The grouped voice controls should use a subtle separator between preview and more actions."
        )
    }

    func testGenerationParametersMoveIntoLeftSidebarSections() throws {
        let source = try generationParameterSidebarSource()

        XCTAssertTrue(
            source.contains("struct GenerationParameterSidebarView"),
            "GenerateView should move generation parameters into a dedicated left sidebar."
        )
        XCTAssertTrue(
            source.contains("private var voiceParameterSection"),
            "The generation sidebar should put the voice section at the top."
        )
        XCTAssertTrue(
            source.contains("private var commonParameterSection"),
            "The generation sidebar should keep common parameters in the middle."
        )
        XCTAssertTrue(
            source.contains("private var advancedParameterSection"),
            "The generation sidebar should keep advanced parameters at the bottom."
        )
    }

    func testGenerateViewBodyOnlyRendersWorkspacePane() throws {
        let source = try generateViewSource()

        XCTAssertFalse(
            source.contains("HStack(spacing: 0) {\n            generationParameterSidebar"),
            "GenerateView should not keep the parameter sidebar as a manual content column."
        )
        XCTAssertTrue(
            source.contains("var body: some View {\n        generationWorkspacePane"),
            "GenerateView should render only the right-side generation workspace; the parameter sidebar belongs to ContentView's NavigationSplitView."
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

    func testActiveGenerationProgressAlignsWithSidebarTop() throws {
        let source = try generateViewSource()
        guard let start = source.range(of: "private var activeAudioGenerationState") else {
            return XCTFail("GenerateView should keep an active generation state.")
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "private var synthesisStatusModule")?.lowerBound ?? suffix.endIndex
        let activeSource = String(suffix[..<end])

        XCTAssertFalse(
            activeSource.contains(".padding(24)"),
            "The active generation pane should not add top padding above the progress module."
        )
        XCTAssertTrue(
            activeSource.contains(".padding(.top, GenerateWorkspaceLayout.activeTopInset)"),
            "The active generation pane should use a small top inset so the progress module visually aligns with the sidebar."
        )
        XCTAssertTrue(
            source.contains("private enum GenerateWorkspaceLayout"),
            "GenerateView should centralize active workspace alignment constants."
        )
        XCTAssertTrue(
            activeSource.contains(".padding(.horizontal, 24)"),
            "The active generation pane should keep horizontal spacing from the split view edge."
        )
        XCTAssertTrue(
            activeSource.contains(".padding(.bottom, 24)"),
            "The active generation pane should keep bottom spacing for the footer actions."
        )
    }

    func testActiveGenerationScrollViewProvidesGeneratedAudioScrollCallback() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("ScrollViewReader { proxy in"),
            "The active generation workspace should own the scroll-view proxy for generated audio rows."
        )
        XCTAssertTrue(
            source.contains("proxy.scrollTo(audioID, anchor: .center)"),
            "Generated audio playback should scroll the active row into the center of the workspace."
        )
        XCTAssertTrue(
            source.contains("scrollToGeneratedAudio:"),
            "GenerateView should pass the generated-audio scroll callback into the review list."
        )
    }

    func testGenerateViewOffersSelectedAudioRegeneration() throws {
        let source = try generateViewSource()

        XCTAssertTrue(
            source.contains("private var selectedRegenerationCount"),
            "GenerateView should count selected completed audio rows before enabling batch regeneration."
        )
        XCTAssertTrue(
            source.contains("isConfirmingRegenerateSelected"),
            "GenerateView should confirm the destructive replacement of selected audio rows."
        )
        XCTAssertFalse(
            source.contains("isConfirmingRegenerateAll"),
            "Selected regeneration should be the only regeneration action."
        )
        XCTAssertFalse(
            source.contains("重新生成全部"),
            "Selecting every row should replace the separate regenerate-all action."
        )
        XCTAssertTrue(
            source.contains("Label(\"重新生成已选 \\(selectedRegenerationCount)\", systemImage: \"arrow.clockwise\")"),
            "GenerateView should expose a selected-audio regeneration action with the current count."
        )
        XCTAssertTrue(
            source.contains("regenerateSelectedAudios()"),
            "The selected-audio action should submit both staged text and inserted drafts."
        )
        XCTAssertTrue(
            source.contains("hasSelectedAudioAwaitingGeneration"),
            "Concatenation should remain unavailable while selected staged content has no generated audio."
        )
        XCTAssertTrue(
            source.contains("draftState: $store.audioReviewDraftState"),
            "GenerateView should share staged review edits through TaskStore."
        )
        XCTAssertFalse(
            source.contains("Label(\"导出所选文稿\", systemImage: \"doc.text\")"),
            "Selected transcript export should live in the shared toolbar export menu, not the page footer."
        )
    }

    func testInsertedAudioDraftsParticipateInSelectionAndBatchRegeneration() throws {
        let source = try generatedAudioReviewSource()

        XCTAssertTrue(
            source.contains("@Binding var draftState: AudioReviewDraftState"),
            "The audio review should keep staged edits in shared state instead of row-local state."
        )
        XCTAssertTrue(
            source.contains("Toggle(\"\", isOn: $isSelected)"),
            "Inserted drafts should expose a real selection checkbox."
        )
        XCTAssertTrue(
            source.contains("PendingGeneratedAudioDraft(afterAudioID: audio.id)"),
            "New rows should enter the shared pending-draft collection for batch generation."
        )
        XCTAssertTrue(
            source.contains("Toggle(isOn: allSelectableAudioSelection)"),
            "The review list should provide a bottom select-all checkbox after its rows."
        )
        XCTAssertFalse(
            source.contains("Button(\"全选\")"),
            "The bottom select-all control should match the checkbox style used at the top."
        )
    }

    func testGeneratedAudioHeaderStartsWithSelectAllWithoutTitle() throws {
        let source = try generatedAudioReviewSource()
        guard let start = source.range(of: "var body: some View") else {
            return XCTFail("GeneratedAudioReviewView should keep a body.")
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "LazyVStack(spacing: 8)")?.lowerBound ?? suffix.endIndex
        let headerSource = String(suffix[..<end])

        XCTAssertFalse(
            headerSource.contains("Text(\"已生成音频\")"),
            "The generated-audio header should not render a separate title row label."
        )
        guard let toggleRange = headerSource.range(of: "Toggle(isOn: allSelectableAudioSelection)") else {
            return XCTFail("The generated-audio header should keep the select-all toggle.")
        }
        guard let countRange = headerSource.range(of: "Text(\"\\(selectedAudioCount) / \\(selectableAudioCount)\")") else {
            return XCTFail("The generated-audio header should keep the selected/available count.")
        }
        XCTAssertLessThan(
            toggleRange.lowerBound,
            countRange.lowerBound,
            "The select-all toggle should appear at the leading side of the generated-audio header before the count."
        )
        XCTAssertTrue(
            headerSource.contains(".padding(.leading, GeneratedAudioReviewLayout.rowPadding)"),
            "The select-all header should align with the row checkboxes by using the same leading inset as generated-audio rows."
        )
        XCTAssertTrue(
            source.contains("private enum GeneratedAudioReviewLayout"),
            "GeneratedAudioReviewView should centralize row inset constants used by the header and rows."
        )
        XCTAssertTrue(
            source.contains(".padding(GeneratedAudioReviewLayout.rowPadding)"),
            "Generated-audio rows should use the shared row padding constant that aligns the header checkbox."
        )
    }

    func testGeneratedAudioRowsRenderWaveformBesideTextEditor() throws {
        let source = try generatedAudioReviewSource() + audioWaveformViewSource()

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
        let source = try generatedAudioReviewSource() + audioWaveformViewSource()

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
        let source = try generatedAudioReviewSource()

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
        let source = try generatedAudioReviewSource()
        guard let toggleRange = source.range(of: "private func togglePlayback") else {
            return XCTFail("GenerateView should keep generated audio playback in a local toggle helper.")
        }
        let suffix = String(source[toggleRange.lowerBound...])
        let end = suffix.range(of: "private func playFromWaveform")?.lowerBound ?? suffix.endIndex
        let toggleSource = String(suffix[..<end])

        guard let reuseRange = toggleSource.range(of: "playbackController.toggleCurrent(id: audio.id)") else {
            return XCTFail("Generated audio playback should try reusing the current audio instance first.")
        }
        guard let beginPlaybackRange = toggleSource.range(of: "beginPlayback(audio)") else {
            return XCTFail("Generated audio playback should start a new sound when no current instance exists.")
        }

        XCTAssertLessThan(
            reuseRange.lowerBound,
            beginPlaybackRange.lowerBound,
            "Generated audio playback should avoid constructing a replacement NSSound when the current audio ID can be toggled."
        )
        XCTAssertTrue(
            source.contains("private func playableSound(for audio: GeneratedAudio) -> NSSound?"),
            "Generated audio playback should centralize creation of a new NSSound for a playable row."
        )
    }

    func testGeneratedAudioReviewSupportsContinuousPlaybackAndPlaybackBorder() throws {
        let source = try generatedAudioReviewSource()

        XCTAssertTrue(
            source.contains("isContinuousPlaybackEnabled"),
            "Generated audio review should own the transient continuous-playback switch state."
        )
        XCTAssertTrue(
            source.contains("Image(systemName: \"repeat\")"),
            "Generated audio review should expose continuous playback through a repeat icon."
        )
        XCTAssertTrue(
            source.contains("GeneratedAudioPlaybackQueue"),
            "Generated audio review should use the playback queue for automatic progression."
        )
        XCTAssertTrue(
            source.contains("advanceContinuousPlayback"),
            "Generated audio review should advance to the next playable row when the active audio ends."
        )
        XCTAssertTrue(
            source.contains("isHovered || isPlaying"),
            "The playing row should reuse the existing hover border treatment."
        )
    }

    func testGeneratedAudioWaveformUsesGrayProgressWithoutPlayheadLine() throws {
        let source = try audioWaveformViewSource()

        XCTAssertTrue(
            source.contains("palette.waveformBase"),
            "Waveform bars should use the theme waveform base token instead of the app accent color."
        )
        XCTAssertTrue(
            source.contains("palette.waveformPlayed"),
            "Waveform playback progress should use the theme waveform played token."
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

    func testAdvancedParametersAreCollapsedByDefault() throws {
        let source = try generationParameterSidebarSource()

        XCTAssertTrue(
            source.contains("@State private var isAdvancedParametersExpanded = false"),
            "Advanced parameters should be collapsed by default in the parameter sidebar."
        )
        XCTAssertTrue(
            source.contains("if isAdvancedParametersExpanded"),
            "Advanced parameters should only render their controls when the advanced section is expanded."
        )
    }

    func testGenerationParameterHeaderOwnsResetButtonAndDivider() throws {
        let source = try generationParameterSidebarSource()

        XCTAssertTrue(
            source.contains("private var generationParameterHeader"),
            "The parameter sidebar should extract a header row for the title and reset button."
        )
        XCTAssertTrue(
            source.contains("Label(\"重置参数\", systemImage: \"arrow.counterclockwise\")"),
            "The reset button should keep an accessible label on the same row as the generation parameter title."
        )
        XCTAssertTrue(
            source.contains(".labelStyle(.iconOnly)"),
            "The reset button should render as an icon-only control in the sidebar header."
        )
        XCTAssertTrue(
            source.contains("Divider()"),
            "A thin divider should sit directly under the generation parameter header row."
        )
    }

    func testAdvancedParameterTitleUsesFullWidthClickableLabel() throws {
        let source = try generationParameterSidebarSource()

        guard let advancedRange = source.range(of: "private var advancedParameterSection") else {
            return XCTFail("GenerateView should keep an advanced parameter section.")
        }
        let suffix = String(source[advancedRange.lowerBound...])
        let end = suffix.range(of: "private var voicePresetPanel")?.lowerBound ?? suffix.endIndex
        let advancedSource = String(suffix[..<end])

        XCTAssertTrue(
            advancedSource.contains("Button {"),
            "The advanced section header should be a button so both the icon and text can toggle it."
        )
        XCTAssertTrue(
            advancedSource.contains("isAdvancedParametersExpanded.toggle()"),
            "Clicking the advanced row should expand or collapse the advanced controls."
        )
        XCTAssertTrue(
            advancedSource.contains("HStack"),
            "The advanced disclosure label should use a full-width row."
        )
        XCTAssertTrue(
            advancedSource.contains("Spacer()"),
            "The advanced disclosure label should fill the sidebar width so the whole title row is clickable."
        )
        XCTAssertTrue(
            advancedSource.contains(".contentShape(Rectangle())"),
            "The advanced disclosure label should make the full row a click target."
        )
        XCTAssertTrue(
            advancedSource.contains(".buttonStyle(.plain)"),
            "The advanced row should keep the sidebar label styling while behaving as a button."
        )
    }

    func testSidebarParameterControlsAvoidOldWideFrames() throws {
        let source = try generationScreenSource()

        XCTAssertFalse(
            source.contains(".frame(width: 260)"),
            "Sidebar parameters should not keep the old wide device picker frame."
        )
        XCTAssertFalse(
            source.contains(".frame(minWidth: 300)"),
            "Sidebar parameters should not keep old minimum text-field widths that overflow the parameter sidebar."
        )
        XCTAssertFalse(
            source.contains("Grid(alignment: .leadingFirstTextBaseline"),
            "Sidebar parameters should use vertical field rows instead of the old wide two-column grid."
        )
    }

    func testBoundedParameterRowsUseInspectorStyleSliders() throws {
        let source = try generationParameterRowsSource()
        let doubleRowSource = try boundedDoubleParameterRowSource()
        let intRowSource = try boundedIntParameterRowSource()

        XCTAssertTrue(
            doubleRowSource.contains("PlainParameterSlider(value: boundedValue, in: range, step: step)"),
            "Double generation parameters should keep a compact draggable slider."
        )
        XCTAssertTrue(
            intRowSource.contains("PlainParameterSlider(value: sliderValue, in: doubleRange, step: Double(step))"),
            "Integer generation parameters should keep a compact draggable slider."
        )
        XCTAssertFalse(
            doubleRowSource.contains("Stepper("),
            "Double parameter rows should not keep the old stepper control."
        )
        XCTAssertFalse(
            intRowSource.contains("Stepper("),
            "Integer parameter rows should not keep the old stepper control."
        )
        XCTAssertTrue(
            source.contains("struct ParameterValueFieldModifier"),
            "Parameter value text fields should share a compact right-aligned value-box style."
        )
        XCTAssertTrue(
            source.contains(".modifier(ParameterValueFieldModifier(width:"),
            "Parameter rows should render the current value in a compact right-side value field."
        )
        XCTAssertTrue(
            source.contains("slider.numberOfTickMarks = 0"),
            "Parameter sliders should not show tick-mark decoration below the track."
        )
        XCTAssertTrue(
            source.contains("slider.allowsTickMarkValuesOnly = false"),
            "Parameter sliders should remain freely draggable instead of depending on visible tick marks."
        )
    }

    func testBoundedParameterValueFieldsOnlyEditAfterClick() throws {
        let doubleRowSource = try boundedDoubleParameterRowSource()
        let intRowSource = try boundedIntParameterRowSource()

        XCTAssertTrue(
            doubleRowSource.contains("@State private var isEditingValue = false"),
            "Double parameter rows should normally render a plain value instead of an always-visible text field."
        )
        XCTAssertTrue(
            intRowSource.contains("@State private var isEditingValue = false"),
            "Integer parameter rows should normally render a plain value instead of an always-visible text field."
        )
        XCTAssertTrue(
            doubleRowSource.contains("if isEditingValue"),
            "Double parameter rows should show the text field only while editing."
        )
        XCTAssertTrue(
            intRowSource.contains("if isEditingValue"),
            "Integer parameter rows should show the text field only while editing."
        )
        XCTAssertTrue(
            doubleRowSource.contains("Text(formattedValue)"),
            "Double parameter rows should show a non-editing formatted value by default."
        )
        XCTAssertTrue(
            intRowSource.contains("Text(formattedValue)"),
            "Integer parameter rows should show a non-editing formatted value by default."
        )
        XCTAssertTrue(
            doubleRowSource.contains(".onTapGesture { isEditingValue = true }"),
            "Clicking the double parameter value should switch it into editing mode."
        )
        XCTAssertTrue(
            intRowSource.contains(".onTapGesture { isEditingValue = true }"),
            "Clicking the integer parameter value should switch it into editing mode."
        )
    }

    func testBoundedParameterValueFieldsKeepStableHeightWhenEditing() throws {
        let source = try generationParameterRowsSource()

        XCTAssertTrue(
            source.contains("private enum ParameterValueLayout"),
            "Parameter value fields should share layout constants so text and editing states stay the same size."
        )
        XCTAssertTrue(
            source.contains("static let height: CGFloat"),
            "Parameter value fields should define one fixed height for both text and text-field states."
        )
        XCTAssertEqual(
            source.components(separatedBy: "height: ParameterValueLayout.height").count - 1,
            2,
            "Both ParameterValueFieldModifier and ParameterValueTextModifier should apply the same fixed height to avoid row jumps when editing."
        )
    }

    func testBoundedParameterValueFieldsDismissWhenClickingOutsideEditor() throws {
        let source = try generationParameterRowsSource()
        let doubleRowSource = try boundedDoubleParameterRowSource()
        let intRowSource = try boundedIntParameterRowSource()

        XCTAssertTrue(
            source.contains("private struct ParameterValueOutsideClickMonitor: NSViewRepresentable"),
            "Parameter value editing should use a narrow AppKit bridge to detect clicks outside the active value field."
        )
        XCTAssertTrue(
            doubleRowSource.contains("ParameterValueOutsideClickMonitor(isEnabled: isEditingValue)"),
            "Double parameter value fields should dismiss editing when the user clicks elsewhere."
        )
        XCTAssertTrue(
            intRowSource.contains("ParameterValueOutsideClickMonitor(isEnabled: isEditingValue)"),
            "Integer parameter value fields should dismiss editing when the user clicks elsewhere."
        )
        XCTAssertTrue(
            source.contains("NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown])"),
            "The outside-click monitor should observe local mouse clicks so non-focusable sidebar areas can close the editor."
        )
    }

    func testEmptyGeneratedAudioStateCentersProgressAndButtonsInRightPane() throws {
        let source = try sourceFile("Views/GenerateView.swift")

        XCTAssertTrue(
            source.contains("private var generationWorkspacePane"),
            "GenerateView should isolate the right-side generation workspace pane."
        )
        XCTAssertTrue(
            source.contains("private var emptyAudioGenerationState"),
            "GenerateView should have an empty-audio state for centering progress and actions before generation starts."
        )
        XCTAssertTrue(
            source.contains("GenerationProgressView(store: store, showsDiagnosticLogs: false)")
                && source.contains("footerActions"),
            "The empty state should keep progress above the generation action buttons."
        )
        XCTAssertTrue(
            source.contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)"),
            "The empty-audio state should center progress and actions in the right pane."
        )
    }

    func testGenerationScreensUseThemePalette() throws {
        let source = try generateViewSource()
            + generationParameterSidebarSource()
            + generationParameterRowsSource()
            + generationProgressViewSource()
            + generatedAudioReviewSource()
            + voiceLibrarySheetSource()
            + actionPopoverSource()

        XCTAssertTrue(source.contains("@Environment(\\.themePalette) private var palette"))
        XCTAssertTrue(source.contains("palette.surface"))
        XCTAssertTrue(source.contains("palette.border"))
        XCTAssertTrue(source.contains("palette.accent"))
        XCTAssertTrue(source.contains("palette.statusError"))
    }

    func testGenerationNativeControlsUseThemeAccentTint() throws {
        let progressSource = try generationProgressViewSource()
        let parameterRowsSource = try generationParameterRowsSource()

        XCTAssertTrue(
            progressSource.contains(".tint(palette.accent)"),
            "Generation progress bars should use the active theme accent instead of the system default accent."
        )
        XCTAssertTrue(
            parameterRowsSource.contains("@Environment(\\.themePalette) private var palette"),
            "The AppKit-backed parameter slider should read the active theme palette."
        )
        XCTAssertTrue(
            parameterRowsSource.contains("slider.trackFillColor = NSColor(palette.accent)"),
            "The AppKit-backed parameter slider should color its filled track with the active theme accent."
        )
    }

    func testAudioWaveformUsesPaletteTokens() throws {
        let source = try sourceFile("Views/AudioWaveformView.swift")

        XCTAssertTrue(source.contains("@Environment(\\.themePalette) private var palette"))
        XCTAssertTrue(source.contains("palette.waveformBase"))
        XCTAssertTrue(source.contains("palette.waveformPlayed"))
    }

    private func generateViewSource() throws -> String {
        try sourceFile("Views/GenerateView.swift")
    }

    private func generationScreenSource() throws -> String {
        try [
            "Views/GenerateView.swift",
            "Views/GenerationParameterSidebarView.swift",
            "Views/GeneratedAudioReviewView.swift",
            "Views/ActionPopoverButton.swift",
            "Views/AudioWaveformView.swift",
            "Views/GenerationParameterRows.swift"
        ]
        .map(sourceFile)
        .joined(separator: "\n")
    }

    private func generationProgressViewSource() throws -> String {
        try sourceFile("Views/GenerationProgressView.swift")
    }

    private func audioWaveformViewSource() throws -> String {
        try sourceFile("Views/AudioWaveformView.swift")
    }

    private func voicePresetPanelSource() throws -> String {
        let source = try generationParameterSidebarSource()
        guard let start = source.range(of: "private var voicePresetPanel") else {
            throw NSError(domain: "GenerateViewSourceTests", code: 1)
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "private var currentVoicePreset")?.lowerBound ?? suffix.endIndex
        return String(suffix[..<end])
    }

    private func generationParameterSidebarSource() throws -> String {
        try sourceFile("Views/GenerationParameterSidebarView.swift")
    }

    private func boundedDoubleParameterRowSource() throws -> String {
        let source = try generationParameterRowsSource()
        guard let start = source.range(of: "struct BoundedDoubleParameterRow") else {
            throw NSError(domain: "GenerateViewSourceTests", code: 1)
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "struct BoundedIntParameterRow")?.lowerBound ?? suffix.endIndex
        return String(suffix[..<end])
    }

    private func boundedIntParameterRowSource() throws -> String {
        let source = try generationParameterRowsSource()
        guard let start = source.range(of: "struct BoundedIntParameterRow") else {
            throw NSError(domain: "GenerateViewSourceTests", code: 1)
        }
        let suffix = String(source[start.lowerBound...])
        let end = suffix.range(of: "struct ParameterValueFieldModifier")?.lowerBound ?? suffix.endIndex
        return String(suffix[..<end])
    }

    private func generatedAudioReviewSource() throws -> String {
        try sourceFile("Views/GeneratedAudioReviewView.swift")
    }

    private func actionPopoverSource() throws -> String {
        try sourceFile("Views/ActionPopoverButton.swift")
    }

    private func voiceLibrarySheetSource() throws -> String {
        try sourceFile("Views/VoiceLibrarySheet.swift")
    }

    private func generationParameterRowsSource() throws -> String {
        try sourceFile("Views/GenerationParameterRows.swift")
    }

    private func sourceFile(_ path: String) throws -> String {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let packageRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceURL = packageRoot
            .appendingPathComponent("Sources/TTScc")
            .appendingPathComponent(path)
        return try String(contentsOf: sourceURL, encoding: .utf8)
    }
}
