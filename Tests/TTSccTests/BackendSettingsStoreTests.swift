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

    func testBackendSettingsStoreMigratesLegacySettingsToIndexTTS2() throws {
        let settingsURL = temporarySettingsURL()
        try FileManager.default.createDirectory(
            at: settingsURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(#"{"indexTTSRootPath":"/legacy/index-tts","modelDirectoryPath":"/legacy/models"}"#.utf8)
            .write(to: settingsURL)

        let loaded = try BackendSettingsStore(fileURL: settingsURL).load()

        XCTAssertEqual(loaded.selectedVersion, .v2)
        XCTAssertEqual(
            loaded.indexTTS2,
            IndexTTSRuntimeSettings(rootPath: "/legacy/index-tts", modelDirectoryPath: "/legacy/models")
        )
        XCTAssertEqual(
            loaded.indexTTS25,
            IndexTTSRuntimeSettings(
                rootPath: "/path/to/index-tts-2.5",
                modelDirectoryPath: nil
            )
        )
        XCTAssertEqual(loaded.activeRuntime, loaded.indexTTS2)
        XCTAssertEqual(loaded.defaultModelDirectoryPath, "/legacy/models")
    }

    func testBackendSettingsStorePersistsBothVersionedRuntimes() throws {
        let settingsURL = temporarySettingsURL()
        let store = BackendSettingsStore(fileURL: settingsURL)
        let settings = BackendSettings(
            selectedVersion: .v2_5,
            indexTTS2: IndexTTSRuntimeSettings(
                rootPath: "/tmp/index-tts-v2",
                modelDirectoryPath: "/tmp/models-v2"
            ),
            indexTTS25: IndexTTSRuntimeSettings(
                rootPath: "/tmp/index-tts-2.5",
                modelDirectoryPath: "/tmp/models-2.5"
            )
        )

        try store.save(settings)

        let loaded = try store.load()
        XCTAssertEqual(loaded, settings)
        XCTAssertEqual(loaded.activeRuntime, settings.indexTTS25)
        XCTAssertEqual(loaded.indexTTSRootPath, "/tmp/index-tts-2.5")
        XCTAssertEqual(loaded.defaultModelDirectoryPath, "/tmp/models-2.5")

        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(contentsOf: settingsURL)) as? [String: Any]
        )
        XCTAssertNil(object["indexTTSRootPath"])
        XCTAssertNil(object["modelDirectoryPath"])
        XCTAssertEqual(object["selectedVersion"] as? String, "2.5")
        XCTAssertNotNil(object["indexTTS2"])
        XCTAssertNotNil(object["indexTTS25"])
    }

    private func temporarySettingsURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("backend-settings.json")
    }
}
