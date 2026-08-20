import XCTest
@testable import TTScc

final class VoicePresetStoreTests: XCTestCase {
    func testCreateCopiesAudioIntoManagedVoiceDirectoryAndSortsByUpdatedAtDescending() throws {
        let directory = temporaryDirectory()
        let store = VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        let olderSource = try writeAudioFile(named: "narrator.wav", in: directory)
        let newerSource = try writeAudioFile(named: "character.wav", in: directory)

        let older = try store.create(name: "旁白", sourceAudioURL: olderSource, updatedAt: Date(timeIntervalSince1970: 100))
        let newer = try store.create(name: "角色", sourceAudioURL: newerSource, updatedAt: Date(timeIntervalSince1970: 200))

        let presets = try store.loadPresets()

        XCTAssertEqual(presets.map(\.id), [newer.id, older.id])
        XCTAssertEqual(presets.map(\.name), ["角色", "旁白"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: older.audioPath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: newer.audioPath))
        XCTAssertNotEqual(older.audioPath, olderSource.path)
        XCTAssertNotEqual(newer.audioPath, newerSource.path)
    }

    func testCreateRejectsDuplicateName() throws {
        let directory = temporaryDirectory()
        let store = VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        let source = try writeAudioFile(named: "voice.wav", in: directory)
        _ = try store.create(name: "旁白", sourceAudioURL: source)

        XCTAssertThrowsError(try store.create(name: " 旁白 ", sourceAudioURL: source)) { error in
            XCTAssertEqual(error as? VoicePresetStoreError, .duplicateName)
        }
    }

    func testUpdateCanRenameAndReplaceManagedAudioFile() throws {
        let directory = temporaryDirectory()
        let store = VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        let oldSource = try writeAudioFile(named: "old.wav", in: directory)
        let newSource = try writeAudioFile(named: "new.wav", in: directory)
        let preset = try store.create(name: "旁白", sourceAudioURL: oldSource, updatedAt: Date(timeIntervalSince1970: 100))
        let oldManagedPath = preset.audioPath

        let updated = try store.update(
            presetID: preset.id,
            name: "新旁白",
            sourceAudioURL: newSource,
            updatedAt: Date(timeIntervalSince1970: 200)
        )

        XCTAssertEqual(updated.id, preset.id)
        XCTAssertEqual(updated.name, "新旁白")
        XCTAssertTrue(updated.audioPath.hasSuffix("new.wav"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldManagedPath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: updated.audioPath))
    }

    func testDeletePresetRemovesMetadataAndManagedAudioDirectory() throws {
        let directory = temporaryDirectory()
        let store = VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        let keptSource = try writeAudioFile(named: "kept.wav", in: directory)
        let deletedSource = try writeAudioFile(named: "deleted.wav", in: directory)
        let kept = try store.create(name: "保留", sourceAudioURL: keptSource, updatedAt: Date(timeIntervalSince1970: 100))
        let deleted = try store.create(name: "删除", sourceAudioURL: deletedSource, updatedAt: Date(timeIntervalSince1970: 200))

        try store.deletePreset(deleted.id)

        let presets = try store.loadPresets()
        XCTAssertEqual(presets.map(\.id), [kept.id])
        XCTAssertEqual(presets.map(\.name), ["保留"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: kept.audioPath))
        XCTAssertFalse(FileManager.default.fileExists(atPath: deleted.audioPath))
    }

    func testLoadMigratesExistingExternalAudioPathIntoManagedDirectory() throws {
        let directory = temporaryDirectory()
        let fileURL = directory.appendingPathComponent("voice-presets.json")
        let source = try writeAudioFile(named: "external.wav", in: directory)
        let preset = VoicePreset(
            id: UUID(),
            name: "旧音色",
            audioPath: source.path,
            createdAt: Date(timeIntervalSince1970: 100),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode([preset]).write(to: fileURL)
        let store = VoicePresetStore(fileURL: fileURL)

        let presets = try store.loadPresets()

        XCTAssertEqual(presets.count, 1)
        XCTAssertEqual(presets[0].id, preset.id)
        XCTAssertNotEqual(presets[0].audioPath, source.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: presets[0].audioPath))
    }

    func testCreateRejectsEmptyNameAndMissingAudioPath() throws {
        let directory = temporaryDirectory()
        let store = VoicePresetStore(fileURL: directory.appendingPathComponent("voice-presets.json"))
        let source = try writeAudioFile(named: "voice.wav", in: directory)

        XCTAssertThrowsError(try store.create(name: " ", sourceAudioURL: source)) { error in
            XCTAssertEqual(error as? VoicePresetStoreError, .emptyName)
        }

        XCTAssertThrowsError(try store.create(name: "旁白", sourceAudioURL: directory.appendingPathComponent("missing.wav"))) { error in
            XCTAssertEqual(error as? VoicePresetStoreError, .emptyAudioPath)
        }
    }

    private func temporaryDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    private func writeAudioFile(named fileName: String, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName)
        try Data("audio".utf8).write(to: url)
        return url
    }
}
