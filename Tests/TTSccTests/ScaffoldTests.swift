import XCTest
@testable import TTScc

final class ScaffoldTests: XCTestCase {
    func testTaskStoreCanBeCreated() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let store = TaskStore(
            projectLibraryStore: ProjectLibraryStore(fileURL: directory.appendingPathComponent("projects.json")),
            voicePresetStore: VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        )

        XCTAssertNotNil(store)
    }
}
