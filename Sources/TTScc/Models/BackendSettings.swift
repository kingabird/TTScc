import Foundation

public enum IndexTTSVersion: String, Codable, CaseIterable, Identifiable {
    case v2 = "2"
    case v2_5 = "2.5"

    public var id: String { rawValue }
}

public struct IndexTTSRuntimeSettings: Codable, Equatable {
    public var rootPath: String
    public var modelDirectoryPath: String?

    public init(rootPath: String, modelDirectoryPath: String? = nil) {
        self.rootPath = rootPath
        self.modelDirectoryPath = modelDirectoryPath
    }
}

public struct BackendSettings: Codable, Equatable {
    public var selectedVersion: IndexTTSVersion
    public var indexTTS2: IndexTTSRuntimeSettings
    public var indexTTS25: IndexTTSRuntimeSettings

    public init(
        selectedVersion: IndexTTSVersion,
        indexTTS2: IndexTTSRuntimeSettings,
        indexTTS25: IndexTTSRuntimeSettings
    ) {
        self.selectedVersion = selectedVersion
        self.indexTTS2 = indexTTS2
        self.indexTTS25 = indexTTS25
    }

    public init(indexTTSRootPath: String, modelDirectoryPath: String? = nil) {
        self.init(
            selectedVersion: .v2,
            indexTTS2: IndexTTSRuntimeSettings(
                rootPath: indexTTSRootPath,
                modelDirectoryPath: modelDirectoryPath
            ),
            indexTTS25: Self.defaultIndexTTS25Runtime
        )
    }

    public var activeRuntime: IndexTTSRuntimeSettings {
        get {
            switch selectedVersion {
            case .v2:
                indexTTS2
            case .v2_5:
                indexTTS25
            }
        }
        set {
            switch selectedVersion {
            case .v2:
                indexTTS2 = newValue
            case .v2_5:
                indexTTS25 = newValue
            }
        }
    }

    public var indexTTSRootPath: String {
        get { activeRuntime.rootPath }
        set { activeRuntime.rootPath = newValue }
    }

    public var modelDirectoryPath: String? {
        get { activeRuntime.modelDirectoryPath }
        set { activeRuntime.modelDirectoryPath = newValue }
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
            .appendingPathComponent(selectedVersion == .v2 ? "checkpoints" : "checkpoints_25", isDirectory: true)
            .path
    }

    public var defaultModelDirectoryPath: String {
        let trimmedModelDirectoryPath = modelDirectoryPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedModelDirectoryPath.isEmpty ? derivedModelDirectoryPath : trimmedModelDirectoryPath
    }

    public var expectedConfigFilename: String { "config.yaml" }

    public static let `default` = BackendSettings(
        selectedVersion: .v2,
        indexTTS2: IndexTTSRuntimeSettings(rootPath: AppPaths.defaultIndexTTSRoot.path),
        indexTTS25: defaultIndexTTS25Runtime
    )

    private static let defaultIndexTTS25Runtime = IndexTTSRuntimeSettings(
        rootPath: AppPaths.defaultIndexTTS25Root.path
    )

    private enum CodingKeys: String, CodingKey {
        case selectedVersion
        case indexTTS2
        case indexTTS25
        case indexTTSRootPath
        case modelDirectoryPath
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let selectedVersion = try container.decodeIfPresent(IndexTTSVersion.self, forKey: .selectedVersion) {
            self.selectedVersion = selectedVersion
            indexTTS2 = try container.decode(IndexTTSRuntimeSettings.self, forKey: .indexTTS2)
            indexTTS25 = try container.decode(IndexTTSRuntimeSettings.self, forKey: .indexTTS25)
            return
        }

        let legacyRootPath = try container.decode(String.self, forKey: .indexTTSRootPath)
        let legacyModelDirectoryPath = try container.decodeIfPresent(String.self, forKey: .modelDirectoryPath)
        selectedVersion = .v2
        indexTTS2 = IndexTTSRuntimeSettings(
            rootPath: legacyRootPath,
            modelDirectoryPath: legacyModelDirectoryPath
        )
        indexTTS25 = Self.defaultIndexTTS25Runtime
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(selectedVersion, forKey: .selectedVersion)
        try container.encode(indexTTS2, forKey: .indexTTS2)
        try container.encode(indexTTS25, forKey: .indexTTS25)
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
