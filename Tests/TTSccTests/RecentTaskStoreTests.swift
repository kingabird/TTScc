import XCTest
@testable import TTScc

final class RecentTaskStoreTests: XCTestCase {
    func testSaveAndLoadRecentTask() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let store = RecentTaskStore(fileURL: directory.appendingPathComponent("recent-task.json"))
        let snapshot = RecentTaskSnapshot(
            sourceText: "正文",
            segments: [Segment(text: "正文")],
            splitSettings: SplitSettings(minCharacters: 1, maxCharacters: 100, silenceMilliseconds: 400),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        )
        try store.save(snapshot)
        XCTAssertEqual(try store.load(), snapshot)
    }
}
