import Foundation

public struct BackendSettings: Codable, Equatable {
    public var indexTTSRootPath: String

    public init(indexTTSRootPath: String) {
        self.indexTTSRootPath = indexTTSRootPath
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

    public var defaultModelDirectoryPath: String {
        indexTTSRootURL
            .appendingPathComponent("checkpoints", isDirectory: true)
            .path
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
