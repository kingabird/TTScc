import XCTest
@testable import TTScc

final class BackendSettingsStoreTests: XCTestCase {
    func testConfigurationRequiresSavedRuntimeDirectoryWithoutCheckingMountedFiles() throws {
        for path in ["", "  \n\t"] {
            XCTAssertFalse(BackendSettings(indexTTSRootPath: path, modelDirectoryPath: "/tmp/models").isConfigured)
        }
        let settings = BackendSettings(indexTTSRootPath: "/Volumes/Offline/index-tts")
        let store = BackendSettingsStore(fileURL: temporarySettingsURL())
        try store.save(settings)
        XCTAssertTrue(try store.load().isConfigured)
    }

    func testBackendSettingsDerivesStandardLocalPathsFromIndexRoot() {
        let settings = BackendSettings(indexTTSRootPath: "/tmp/index-tts")

        XCTAssertEqual(settings.indexTTSPythonPath, "/tmp/index-tts/.venv/bin/python")
        XCTAssertEqual(settings.defaultModelDirectoryPath, "/tmp/index-tts/checkpoints_25")
    }

    func testBackendSettingsUsesModelDirectoryOverrideWhenProvided() {
        let settings = BackendSettings(
            indexTTSRootPath: "/tmp/index-tts",
            modelDirectoryPath: "/tmp/custom-model"
        )

        XCTAssertEqual(settings.derivedModelDirectoryPath, "/tmp/index-tts/checkpoints_25")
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

    func testNewInstallationHasNoMachineSpecificDefaults() {
        XCTAssertEqual(BackendSettings.default.indexTTSRootPath, "")
        XCTAssertEqual(BackendSettings.default.indexTTSPythonPath, "")
        XCTAssertEqual(BackendSettings.default.defaultModelDirectoryPath, "")
        XCTAssertEqual(GenerationSettings().modelDirectory, "")
    }

    func testLegacyFlatSettingsMigrateToIndexTTS25Defaults() throws {
        let store = try storeWithJSON(#"{"indexTTSRootPath":"/legacy/index-tts","modelDirectoryPath":"/legacy/models"}"#)

        XCTAssertEqual(try store.load(), .default)
        try assertOnlyIndexTTS25IsSaved(store)
        XCTAssertEqual(try store.load(), .default)
    }

    func testBothOldVersionSelectionsMigrateToSavedIndexTTS25Paths() throws {
        for version in ["2", "2.5"] {
            let json = """
            {"selectedVersion":"\(version)",
             "indexTTS2":{"rootPath":"/old/tts2","modelDirectoryPath":"/old/models"},
             "indexTTS25":{"rootPath":"/custom/tts25","modelDirectoryPath":"/custom/models25"}}
            """
            let store = try storeWithJSON(json)
            let expected = BackendSettings(indexTTSRootPath: "/custom/tts25", modelDirectoryPath: "/custom/models25")

            XCTAssertEqual(try store.load(), expected)
            try assertOnlyIndexTTS25IsSaved(store)
            XCTAssertEqual(try store.load(), expected)
        }
    }

    func testIndexTTS25SettingsPersistOnlyOneRuntime() throws {
        let store = BackendSettingsStore(fileURL: temporarySettingsURL())
        let settings = BackendSettings(indexTTSRootPath: "/custom/tts25", modelDirectoryPath: "/custom/models25")
        try store.save(settings)

        XCTAssertEqual(try store.load(), settings)
        try assertOnlyIndexTTS25IsSaved(store)
    }

    func testMalformedIndexTTS25SettingsAreNotOverwrittenDuringMigration() throws {
        let store = try storeWithJSON(#"{"selectedVersion":"2","indexTTS25":{"rootPath":42}}"#)
        let before = try Data(contentsOf: store.fileURL)

        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try Data(contentsOf: store.fileURL), before)
    }

    private func assertOnlyIndexTTS25IsSaved(_ store: BackendSettingsStore) throws {
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["indexTTS25"])
    }

    private func storeWithJSON(_ json: String) throws -> BackendSettingsStore {
        let url = temporarySettingsURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: url)
        return BackendSettingsStore(fileURL: url)
    }

    private func temporarySettingsURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("backend-settings.json")
    }
}
