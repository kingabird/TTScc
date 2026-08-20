import Foundation

public struct ProjectSnapshot: Codable, Equatable {
    public var sourceText: String
    public var segments: [Segment]
    public var splitSettings: SplitSettings
    public var generationSettings: GenerationSettings
    public var selectedStep: WizardStep
    public var phase: GenerationPhase
    public var completedSegments: Int
    public var totalSegments: Int
    public var currentSegmentPreview: String
    public var generatedAudios: [GeneratedAudio]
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
        generatedAudios: [GeneratedAudio] = [],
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
        self.generatedAudios = generatedAudios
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
        case generatedAudios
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
        generatedAudios = try container.decodeIfPresent([GeneratedAudio].self, forKey: .generatedAudios) ?? []
        finalOutputPath = try container.decodeIfPresent(String.self, forKey: .finalOutputPath)
        errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        logs = try container.decodeIfPresent([String].self, forKey: .logs) ?? []
    }
}

public struct SavedProject: Identifiable, Codable, Equatable {
    public var id: UUID
    public var updatedAt: Date
    public var snapshot: ProjectSnapshot

    public var title: String {
        let candidates = snapshot.sourceText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            + snapshot.segments.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }

        return candidates.first(where: { !$0.isEmpty }) ?? "Untitled Project"
    }

    public init(id: UUID, updatedAt: Date, snapshot: ProjectSnapshot) {
        self.id = id
        self.updatedAt = updatedAt
        self.snapshot = snapshot
    }
}

public struct ProjectLibraryStore {
    public let fileURL: URL

    public init() {
        self.init(fileURL: AppPaths.projectLibraryFile)
    }

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func loadProjects() throws -> [SavedProject] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let projects = try JSONDecoder.projectLibrary.decode([SavedProject].self, from: data)
        return sorted(projects)
    }

    public func loadProject(_ projectID: UUID) throws -> SavedProject? {
        try loadProjects().first { $0.id == projectID }
    }

    public func upsert(projectID: UUID, snapshot: ProjectSnapshot, updatedAt: Date = Date()) throws {
        var projects = try loadProjects()
        let project = SavedProject(id: projectID, updatedAt: updatedAt, snapshot: snapshot)

        if let index = projects.firstIndex(where: { $0.id == projectID }) {
            projects[index] = project
        } else {
            projects.append(project)
        }

        try save(projects)
    }

    @discardableResult
    public func deleteProject(_ projectID: UUID) throws -> SavedProject? {
        let projects = try loadProjects()
        let deletedProject = projects.first { $0.id == projectID }
        let remainingProjects = projects.filter { $0.id != projectID }
        try save(remainingProjects)
        return deletedProject
    }

    private func save(_ projects: [SavedProject]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.projectLibrary.encode(sorted(projects))
        try data.write(to: fileURL, options: .atomic)
    }

    private func sorted(_ projects: [SavedProject]) -> [SavedProject] {
        projects.sorted { $0.updatedAt > $1.updatedAt }
    }
}

private extension JSONEncoder {
    static var projectLibrary: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var projectLibrary: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
