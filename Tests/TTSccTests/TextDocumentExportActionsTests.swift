import Foundation
import XCTest
@testable import TTScc

final class TextDocumentExportActionsTests: XCTestCase {
    func testSelectedTranscriptUsesCurrentEditsAndSelectedDraftsInListOrder() {
        let firstID = UUID()
        let secondID = UUID()
        let firstAudio = GeneratedAudio(
            segmentID: UUID(),
            ordinal: 1,
            text: "第一段原文。",
            isSelected: true,
            status: .completed
        )
        let secondAudio = GeneratedAudio(
            segmentID: UUID(),
            ordinal: 2,
            text: "第二段不导出。",
            isSelected: false,
            status: .completed
        )
        var first = firstAudio
        var second = secondAudio
        first.id = firstID
        second.id = secondID
        let draftState = AudioReviewDraftState(
            textOverrides: [firstID: "第一段修改后。"],
            insertedDrafts: [
                PendingGeneratedAudioDraft(afterAudioID: firstID, text: "第一段新增。"),
                PendingGeneratedAudioDraft(afterAudioID: secondID, text: "第二段新增但未选。", isSelected: false)
            ]
        )

        XCTAssertEqual(
            TextDocumentExportActions.selectedTranscript(
                generatedAudios: [first, second],
                draftState: draftState
            ),
            "第一段修改后。\n\n第一段新增。"
        )
    }

    func testDefaultFilenameUsesDateAndTranscriptPrefix() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 7, day: 19))!

        XCTAssertEqual(
            TextDocumentExportActions.defaultFilename(
                for: "只要你看过关于 AI 的视频，",
                date: date,
                calendar: calendar
            ),
            "20260719-只要你看过关于 AI 的.txt"
        )
    }
}
