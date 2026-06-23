import Foundation

public struct RecentTaskSnapshot: Codable, Equatable {
    public var sourceText: String
    public var segments: [Segment]
    public var splitSettings: SplitSettings
    public var generationSettings: GenerationSettings
    public var selectedStep: WizardStep
    public var phase: GenerationPhase
    public var completedSegments: Int
    public var totalSegments: Int
    public var currentSegmentPreview: String
    public var finalOutputPath: String?
    public var errorMessage: String?
    public var logs: [String]

    public init(
        sourceText: String,
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        selectedStep: WizardStep,
        phase: GenerationPhase,
        completedSegments: Int = 0,
        totalSegments: Int = 0,
        currentSegmentPreview: String = "",
        finalOutputPath: String? = nil,
        errorMessage: String? = nil,
        logs: [String] = []
    ) {
        self.sourceText = sourceText
        self.segments = segments
        self.splitSettings = splitSettings
        self.generationSettings = generationSettings
        self.selectedStep = selectedStep
        self.phase = phase
        self.completedSegments = completedSegments
        self.totalSegments = totalSegments
        self.currentSegmentPreview = currentSegmentPreview
        self.finalOutputPath = finalOutputPath
        self.errorMessage = errorMessage
        self.logs = logs
    }

    enum CodingKeys: String, CodingKey {
        case sourceText
        case segments
        case splitSettings
        case generationSettings
        case selectedStep
        case phase
        case completedSegments
        case totalSegments
        case currentSegmentPreview
        case finalOutputPath
        case errorMessage
        case logs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sourceText = try container.decode(String.self, forKey: .sourceText)
        segments = try container.decode([Segment].self, forKey: .segments)
        splitSettings = try container.decode(SplitSettings.self, forKey: .splitSettings)
        generationSettings = try container.decode(GenerationSettings.self, forKey: .generationSettings)
        selectedStep = try container.decode(WizardStep.self, forKey: .selectedStep)
        phase = try container.decode(GenerationPhase.self, forKey: .phase)
        completedSegments = try container.decodeIfPresent(Int.self, forKey: .completedSegments) ?? 0
        totalSegments = try container.decodeIfPresent(Int.self, forKey: .totalSegments) ?? 0
        currentSegmentPreview = try container.decodeIfPresent(String.self, forKey: .currentSegmentPreview) ?? ""
        finalOutputPath = try container.decodeIfPresent(String.self, forKey: .finalOutputPath)
        errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        logs = try container.decodeIfPresent([String].self, forKey: .logs) ?? []
    }
}

public struct RecentTaskStore {
    public let fileURL: URL

    public init() {
        self.init(fileURL: AppPaths.recentTaskFile)
    }

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func save(_ snapshot: RecentTaskSnapshot) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.sortedPretty.encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }

    public func load() throws -> RecentTaskSnapshot? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(RecentTaskSnapshot.self, from: data)
    }
}

private extension JSONEncoder {
    static var sortedPretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
