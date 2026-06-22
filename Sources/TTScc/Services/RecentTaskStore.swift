import Foundation

public struct RecentTaskSnapshot: Codable, Equatable {
    public var sourceText: String
    public var segments: [Segment]
    public var splitSettings: SplitSettings
    public var generationSettings: GenerationSettings
    public var selectedStep: WizardStep
    public var phase: GenerationPhase

    public init(
        sourceText: String,
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        selectedStep: WizardStep,
        phase: GenerationPhase
    ) {
        self.sourceText = sourceText
        self.segments = segments
        self.splitSettings = splitSettings
        self.generationSettings = generationSettings
        self.selectedStep = selectedStep
        self.phase = phase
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
