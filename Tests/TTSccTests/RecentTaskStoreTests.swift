import XCTest
@testable import TTScc

final class RecentTaskStoreTests: XCTestCase {
    func testSaveAndLoadRecentTask() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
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

    func testLoadReturnsNilWhenRecentTaskFileIsAbsent() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        let store = RecentTaskStore(fileURL: directory.appendingPathComponent("recent-task.json"))
        XCTAssertNil(try store.load())
    }

    func testLoadThrowsWhenRecentTaskFileContainsInvalidJSON() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        let fileURL = directory.appendingPathComponent("recent-task.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: fileURL)

        let store = RecentTaskStore(fileURL: fileURL)
        XCTAssertThrowsError(try store.load())
    }
}
