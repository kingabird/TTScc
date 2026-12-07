import Foundation

public struct BackendSettings: Codable, Equatable {
    public var indexTTSRootPath: String
    public var modelDirectoryPath: String?

    public var isConfigured: Bool {
        !indexTTSRootPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public init(indexTTSRootPath: String, modelDirectoryPath: String? = nil) {
        self.indexTTSRootPath = indexTTSRootPath
        self.modelDirectoryPath = modelDirectoryPath
    }

    public var indexTTSRootURL: URL {
        URL(fileURLWithPath: indexTTSRootPath, isDirectory: true)
    }

    public var indexTTSPythonPath: String {
        guard !indexTTSRootPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }
        return indexTTSRootURL
            .appendingPathComponent(".venv", isDirectory: true)
            .appendingPathComponent("bin", isDirectory: true)
            .appendingPathComponent("python")
            .path
    }

    public var indexTTSPythonURL: URL {
        URL(fileURLWithPath: indexTTSPythonPath)
    }

    public var derivedModelDirectoryPath: String {
        guard !indexTTSRootPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }
        return indexTTSRootURL
            .appendingPathComponent("checkpoints_25", isDirectory: true)
            .path
    }

    public var defaultModelDirectoryPath: String {
        let trimmedPath = modelDirectoryPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedPath.isEmpty ? derivedModelDirectoryPath : trimmedPath
    }

    public var expectedConfigFilename: String { "config.yaml" }

    public static let `default` = BackendSettings(indexTTSRootPath: "")

    private struct RuntimeSettings: Codable {
        var rootPath: String
        var modelDirectoryPath: String?
    }

    private enum CodingKeys: String, CodingKey {
        case indexTTS25
        case indexTTSRootPath
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if container.contains(.indexTTS25) {
            let runtime = try container.decode(RuntimeSettings.self, forKey: .indexTTS25)
            self.init(indexTTSRootPath: runtime.rootPath, modelDirectoryPath: runtime.modelDirectoryPath)
        } else {
            // The old flat format only configured IndexTTS 2. Never reuse its model paths for 2.5.
            _ = try container.decode(String.self, forKey: .indexTTSRootPath)
            self = .default
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(
            RuntimeSettings(rootPath: indexTTSRootPath, modelDirectoryPath: modelDirectoryPath),
            forKey: .indexTTS25
        )
    }
}

public struct BackendSettingsCheck: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let detail: String
    public let isPassing: Bool

    public init(id: String, title: String, detail: String, isPassing: Bool) {
        self.id = id
        self.title = title
        self.detail = detail
        self.isPassing = isPassing
    }
}
