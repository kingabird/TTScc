import XCTest
@testable import TTScc

final class ProjectLibraryStoreTests: XCTestCase {
    func testUpsertStoresProjectsSortedByUpdatedAtDescending() throws {
        let store = ProjectLibraryStore(fileURL: temporaryLibraryURL())
        let olderID = UUID()
        let newerID = UUID()
        let olderDate = Date(timeIntervalSince1970: 100)
        let newerDate = Date(timeIntervalSince1970: 200)

        try store.upsert(projectID: olderID, snapshot: snapshot(sourceText: "旧项目"), updatedAt: olderDate)
        try store.upsert(projectID: newerID, snapshot: snapshot(sourceText: "新项目"), updatedAt: newerDate)

        let projects = try store.loadProjects()

        XCTAssertEqual(projects.map(\.id), [newerID, olderID])
        XCTAssertEqual(projects.map(\.title), ["新项目", "旧项目"])
    }

    func testUpsertReplacesExistingProjectSnapshot() throws {
        let store = ProjectLibraryStore(fileURL: temporaryLibraryURL())
        let projectID = UUID()

        try store.upsert(projectID: projectID, snapshot: snapshot(sourceText: "第一版"), updatedAt: Date(timeIntervalSince1970: 100))
        try store.upsert(projectID: projectID, snapshot: snapshot(sourceText: "第二版"), updatedAt: Date(timeIntervalSince1970: 200))

        let projects = try store.loadProjects()

        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects[0].id, projectID)
        XCTAssertEqual(projects[0].title, "第二版")
        XCTAssertEqual(projects[0].snapshot.sourceText, "第二版")
    }

    func testDeleteProjectRemovesOnlyMatchingProject() throws {
        let store = ProjectLibraryStore(fileURL: temporaryLibraryURL())
        let keptID = UUID()
        let deletedID = UUID()

        try store.upsert(projectID: keptID, snapshot: snapshot(sourceText: "保留项目"), updatedAt: Date(timeIntervalSince1970: 100))
        try store.upsert(projectID: deletedID, snapshot: snapshot(sourceText: "删除项目"), updatedAt: Date(timeIntervalSince1970: 200))

        try store.deleteProject(deletedID)

        let projects = try store.loadProjects()
        XCTAssertEqual(projects.map(\.id), [keptID])
        XCTAssertEqual(projects.map(\.title), ["保留项目"])
    }

    func testProjectTitleUsesFirstNonEmptySourceLineThenSegmentFallback() throws {
        let store = ProjectLibraryStore(fileURL: temporaryLibraryURL())
        let sourceID = UUID()
        let segmentID = UUID()

        try store.upsert(
            projectID: sourceID,
            snapshot: snapshot(sourceText: "\n  第一行标题  \n第二行"),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        try store.upsert(
            projectID: segmentID,
            snapshot: RecentTaskSnapshot(
                sourceText: "",
                segments: [Segment(text: "  分段标题  ")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .edit,
                phase: .idle
            ),
            updatedAt: Date(timeIntervalSince1970: 90)
        )

        let projects = try store.loadProjects()

        XCTAssertEqual(projects.map(\.title), ["第一行标题", "分段标题"])
    }

    private func snapshot(sourceText: String) -> RecentTaskSnapshot {
        RecentTaskSnapshot(
            sourceText: sourceText,
            segments: [Segment(text: sourceText)],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        )
    }

    private func temporaryLibraryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("projects.json")
    }
}
