import Foundation

public struct SavedProject: Identifiable, Codable, Equatable {
    public var id: UUID
    public var updatedAt: Date
    public var snapshot: RecentTaskSnapshot

    public var title: String {
        let candidates = snapshot.sourceText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            + snapshot.segments.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }

        return candidates.first(where: { !$0.isEmpty }) ?? "Untitled Project"
    }

    public init(id: UUID, updatedAt: Date, snapshot: RecentTaskSnapshot) {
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

    public func upsert(projectID: UUID, snapshot: RecentTaskSnapshot, updatedAt: Date = Date()) throws {
        var projects = try loadProjects()
        let project = SavedProject(id: projectID, updatedAt: updatedAt, snapshot: snapshot)

        if let index = projects.firstIndex(where: { $0.id == projectID }) {
            projects[index] = project
        } else {
            projects.append(project)
        }

        try save(projects)
    }

    public func deleteProject(_ projectID: UUID) throws {
        let projects = try loadProjects().filter { $0.id != projectID }
        try save(projects)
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
