import Foundation

public struct BackendSettings: Codable, Equatable {
    public var indexTTSRootPath: String
    public var modelDirectoryPath: String?

    public init(indexTTSRootPath: String, modelDirectoryPath: String? = nil) {
        self.indexTTSRootPath = indexTTSRootPath
        self.modelDirectoryPath = modelDirectoryPath
    }

    public var indexTTSRootURL: URL {
        URL(fileURLWithPath: indexTTSRootPath, isDirectory: true)
    }

    public var indexTTSPythonPath: String {
        indexTTSRootURL
            .appendingPathComponent(".venv", isDirectory: true)
            .appendingPathComponent("bin", isDirectory: true)
            .appendingPathComponent("python")
            .path
    }

    public var indexTTSPythonURL: URL {
        URL(fileURLWithPath: indexTTSPythonPath)
    }

    public var derivedModelDirectoryPath: String {
        indexTTSRootURL
            .appendingPathComponent("checkpoints", isDirectory: true)
            .path
    }

    public var defaultModelDirectoryPath: String {
        let trimmedModelDirectoryPath = modelDirectoryPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedModelDirectoryPath.isEmpty ? derivedModelDirectoryPath : trimmedModelDirectoryPath
    }

    public static let `default` = BackendSettings(indexTTSRootPath: AppPaths.defaultIndexTTSRoot.path)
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
