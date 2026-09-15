import Foundation

public struct BackendSettingsStore {
    public let fileURL: URL

    public init() {
        self.init(fileURL: AppPaths.backendSettingsFile)
    }

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> BackendSettings {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return .default
        }
        let data = try Data(contentsOf: fileURL)
        let settings = try JSONDecoder().decode(BackendSettings.self, from: data)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if object?["selectedVersion"] != nil || object?["indexTTS2"] != nil || object?["indexTTSRootPath"] != nil {
            try save(settings)
        }
        return settings
    }

    public func save(_ settings: BackendSettings) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try data.write(to: fileURL, options: .atomic)
    }
}
