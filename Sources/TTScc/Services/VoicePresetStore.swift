import Foundation

public enum VoicePresetStoreError: LocalizedError, Equatable {
    case emptyName
    case emptyAudioPath
    case duplicateName
    case presetNotFound

    public var errorDescription: String? {
        switch self {
        case .emptyName:
            "请输入音色名称。"
        case .emptyAudioPath:
            "请先选择要克隆的音色文件。"
        case .duplicateName:
            "已存在同名音色。"
        case .presetNotFound:
            "音色不存在。"
        }
    }
}

public struct VoicePresetStore {
    public let fileURL: URL
    public let voicesDirectory: URL

    public init() {
        self.init(fileURL: AppPaths.voicePresetsFile, voicesDirectory: AppPaths.voiceStorageDirectory)
    }

    public init(fileURL: URL, voicesDirectory: URL? = nil) {
        self.fileURL = fileURL
        self.voicesDirectory = voicesDirectory ?? fileURL.deletingLastPathComponent().appendingPathComponent("voices", isDirectory: true)
    }

    public func loadPresets() throws -> [VoicePreset] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let presets = try JSONDecoder.voicePresets.decode([VoicePreset].self, from: data)
        let migratedPresets = try migrateExternalAudioFilesIfNeeded(presets)
        if migratedPresets != presets {
            try save(migratedPresets)
        }
        return sorted(migratedPresets)
    }

    public func create(name rawName: String, sourceAudioURL: URL, updatedAt: Date = Date()) throws -> VoicePreset {
        let name = try normalizedName(rawName)
        var presets = try loadPresets()
        guard !hasDuplicateName(name, in: presets, excluding: nil) else {
            throw VoicePresetStoreError.duplicateName
        }

        let presetID = UUID()
        let storedAudioURL = try copyAudioFile(sourceAudioURL, for: presetID)
        let preset = VoicePreset(
            id: presetID,
            name: name,
            audioPath: storedAudioURL.path,
            createdAt: updatedAt,
            updatedAt: updatedAt
        )
        presets.append(preset)
        try save(presets)
        return preset
    }

    public func update(
        presetID: UUID,
        name rawName: String,
        sourceAudioURL: URL? = nil,
        updatedAt: Date = Date()
    ) throws -> VoicePreset {
        let name = try normalizedName(rawName)
        var presets = try loadPresets()
        guard let index = presets.firstIndex(where: { $0.id == presetID }) else {
            throw VoicePresetStoreError.presetNotFound
        }

        guard !hasDuplicateName(name, in: presets, excluding: presetID) else {
            throw VoicePresetStoreError.duplicateName
        }

        presets[index].name = name
        presets[index].updatedAt = updatedAt

        if let sourceAudioURL {
            let storedAudioURL = try copyAudioFile(sourceAudioURL, for: presetID)
            presets[index].audioPath = storedAudioURL.path
        }

        try save(presets)
        return presets[index]
    }

    public func deletePreset(_ presetID: UUID) throws {
        let presets = try loadPresets()
        let filteredPresets = presets.filter { $0.id != presetID }
        try save(filteredPresets)
        try? FileManager.default.removeItem(at: voiceDirectory(for: presetID))
    }

    private func save(_ presets: [VoicePreset]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.voicePresets.encode(sorted(presets))
        try data.write(to: fileURL, options: .atomic)
    }

    private func normalizedName(_ rawName: String) throws -> String {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw VoicePresetStoreError.emptyName }
        return name
    }

    private func hasDuplicateName(_ name: String, in presets: [VoicePreset], excluding presetID: UUID?) -> Bool {
        let normalizedName = name.localizedLowercase
        return presets.contains {
            $0.id != presetID && $0.name.localizedLowercase == normalizedName
        }
    }

    private func copyAudioFile(_ sourceURL: URL, for presetID: UUID) throws -> URL {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw VoicePresetStoreError.emptyAudioPath
        }

        let directory = voiceDirectory(for: presetID)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let fileName = sourceURL.lastPathComponent.isEmpty ? "voice.wav" : sourceURL.lastPathComponent
        let destinationURL = directory.appendingPathComponent(fileName)

        if sourceURL.standardizedFileURL.path == destinationURL.standardizedFileURL.path {
            return destinationURL
        }

        for item in (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [] {
            try? fileManager.removeItem(at: item)
        }

        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    private func migrateExternalAudioFilesIfNeeded(_ presets: [VoicePreset]) throws -> [VoicePreset] {
        try presets.map { preset in
            guard !isManagedAudioPath(preset.audioPath) else { return preset }

            let sourceURL = URL(fileURLWithPath: preset.audioPath)
            guard FileManager.default.fileExists(atPath: sourceURL.path) else { return preset }

            var migratedPreset = preset
            migratedPreset.audioPath = try copyAudioFile(sourceURL, for: preset.id).path
            return migratedPreset
        }
    }

    private func isManagedAudioPath(_ path: String) -> Bool {
        let managedRoot = voicesDirectory.standardizedFileURL.path
        let audioPath = URL(fileURLWithPath: path).standardizedFileURL.path
        return audioPath == managedRoot || audioPath.hasPrefix(managedRoot + "/")
    }

    private func voiceDirectory(for presetID: UUID) -> URL {
        voicesDirectory.appendingPathComponent(presetID.uuidString, isDirectory: true)
    }

    private func sorted(_ presets: [VoicePreset]) -> [VoicePreset] {
        presets.sorted {
            if $0.updatedAt == $1.updatedAt {
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
            return $0.updatedAt > $1.updatedAt
        }
    }
}

private extension JSONEncoder {
    static var voicePresets: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var voicePresets: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
