import XCTest
@testable import TTScc

final class BackendSettingsStoreTests: XCTestCase {
    func testBackendSettingsDerivesStandardLocalPathsFromIndexRoot() {
        let settings = BackendSettings(indexTTSRootPath: "/tmp/index-tts")

        XCTAssertEqual(settings.indexTTSPythonPath, "/tmp/index-tts/.venv/bin/python")
        XCTAssertEqual(settings.defaultModelDirectoryPath, "/tmp/index-tts/checkpoints")
    }

    func testBackendSettingsUsesModelDirectoryOverrideWhenProvided() {
        let settings = BackendSettings(
            indexTTSRootPath: "/tmp/index-tts",
            modelDirectoryPath: "/tmp/custom-model"
        )

        XCTAssertEqual(settings.derivedModelDirectoryPath, "/tmp/index-tts/checkpoints")
        XCTAssertEqual(settings.defaultModelDirectoryPath, "/tmp/custom-model")
    }

    func testBackendSettingsStorePersistsAndLoadsSettings() throws {
        let store = BackendSettingsStore(fileURL: temporarySettingsURL())
        let settings = BackendSettings(
            indexTTSRootPath: "/tmp/custom-index-tts",
            modelDirectoryPath: "/tmp/custom-model"
        )

        try store.save(settings)

        XCTAssertEqual(try store.load(), settings)
    }

    private func temporarySettingsURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("backend-settings.json")
    }
}
