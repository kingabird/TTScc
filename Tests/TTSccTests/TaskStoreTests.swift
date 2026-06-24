import XCTest
@testable import TTScc

final class TaskStoreTests: XCTestCase {
    func testSplittingNewTextClearsPreviousGenerationResult() {
        let store = TaskStore(runner: FakePythonJobRunner())
        store.sourceText = "第一段。"
        store.phase = .completed
        store.completedSegments = 2
        store.totalSegments = 2
        store.currentSegmentPreview = "旧段落"
        store.finalOutputPath = "/tmp/old.wav"
        store.logs = ["old log"]

        store.splitSourceText()

        XCTAssertEqual(store.phase, .idle)
        XCTAssertEqual(store.completedSegments, 0)
        XCTAssertEqual(store.totalSegments, 0)
        XCTAssertEqual(store.currentSegmentPreview, "")
        XCTAssertNil(store.finalOutputPath)
        XCTAssertTrue(store.logs.isEmpty)
    }

    func testRestoreCompletedRecentTaskRestoresOutputAndProgress() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        try recentTaskStore.save(
            RecentTaskSnapshot(
                sourceText: "正文",
                segments: [Segment(text: "第一段。")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .generate,
                phase: .completed,
                completedSegments: 1,
                totalSegments: 1,
                currentSegmentPreview: "第一段。",
                finalOutputPath: "/tmp/final.wav",
                errorMessage: nil,
                logs: ["Generated: /tmp/final.wav"]
            )
        )
        let store = TaskStore(runner: FakePythonJobRunner(), recentTaskStore: recentTaskStore)

        store.restoreRecentTask()

        XCTAssertEqual(store.phase, .completed)
        XCTAssertEqual(store.completedSegments, 1)
        XCTAssertEqual(store.totalSegments, 1)
        XCTAssertEqual(store.currentSegmentPreview, "第一段。")
        XCTAssertEqual(store.finalOutputPath, "/tmp/final.wav")
        XCTAssertEqual(store.logs, ["Generated: /tmp/final.wav"])
    }

    func testSavingRecentTaskUpsertsCurrentProjectIntoLibrary() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )
        store.sourceText = "项目第一行\n第二行"
        store.segments = [Segment(text: "项目第一行")]

        store.saveRecentTask()

        let projects = try projectLibraryStore.loadProjects()
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects[0].id, store.currentProjectID)
        XCTAssertEqual(projects[0].title, "项目第一行")
        XCTAssertEqual(projects[0].snapshot.sourceText, "项目第一行\n第二行")
    }

    func testEmptyNewProjectDoesNotAppearInProjectLibrary() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )

        store.startNewProject()

        XCTAssertTrue(try projectLibraryStore.loadProjects().isEmpty)
    }

    func testStartingNewProjectCancelsRunningGeneration() {
        let runner = FakePythonJobRunner()
        let store = TaskStore(runner: runner)
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"
        store.startGeneration()

        store.startNewProject()

        XCTAssertEqual(runner.cancelCount, 1)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertEqual(store.selectedStep, .import)
    }

    func testOpenExistingProjectRestoresSnapshotAndMovesToEditStep() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: RecentTaskSnapshot(
                sourceText: "历史项目",
                segments: [Segment(text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .generate,
                phase: .completed,
                completedSegments: 1,
                totalSegments: 1,
                currentSegmentPreview: "历史分段",
                finalOutputPath: "/tmp/final.wav"
            ),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )

        try store.openProject(projectID)

        XCTAssertEqual(store.currentProjectID, projectID)
        XCTAssertEqual(store.sourceText, "历史项目")
        XCTAssertEqual(store.segments.map(\.text), ["历史分段"])
        XCTAssertEqual(store.selectedStep, .edit)
        XCTAssertEqual(store.phase, .completed)
        XCTAssertEqual(store.finalOutputPath, "/tmp/final.wav")
    }

    func testOpeningExistingProjectCancelsRunningGeneration() throws {
        let runner = FakePythonJobRunner()
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: RecentTaskSnapshot(
                sourceText: "历史项目",
                segments: [Segment(text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .edit,
                phase: .idle
            )
        )
        let store = TaskStore(
            runner: runner,
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )
        store.segments = [Segment(text: "当前分段")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"
        store.startGeneration()

        try store.openProject(projectID)

        XCTAssertEqual(runner.cancelCount, 1)
        XCTAssertEqual(store.currentProjectID, projectID)
        XCTAssertEqual(store.sourceText, "历史项目")
    }

    func testCreateVoicePresetStoresManagedVoicePath() throws {
        let sourceURL = try temporaryAudioFile(named: "voice.wav")
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore
        )

        let preset = try store.createVoicePreset(named: "旁白", sourceAudioURL: sourceURL)

        XCTAssertEqual(preset.name, "旁白")
        XCTAssertNotEqual(preset.audioPath, sourceURL.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: preset.audioPath))
        XCTAssertEqual(store.voicePresets.map(\.id), [preset.id])
        XCTAssertEqual(store.voicePresets.map(\.name), ["旁白"])
        XCTAssertEqual(store.voicePresets.map(\.audioPath), [preset.audioPath])
    }

    func testApplyVoicePresetUpdatesGenerationVoicePathAndSavesRecentTask() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "voice.wav"))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: recentTaskStore,
            projectLibraryStore: ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore
        )

        store.applyVoicePreset(preset.id)

        XCTAssertEqual(store.generationSettings.voicePath, preset.audioPath)
        XCTAssertEqual(try recentTaskStore.load()?.generationSettings.voicePath, preset.audioPath)
    }

    func testUpdateVoicePresetRefreshesCurrentVoicePathWhenCurrentPresetChangesAudio() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "old.wav"))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: recentTaskStore,
            projectLibraryStore: ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore
        )
        store.applyVoicePreset(preset.id)

        let updated = try store.updateVoicePreset(
            preset.id,
            name: "新旁白",
            sourceAudioURL: temporaryAudioFile(named: "new.wav")
        )

        XCTAssertEqual(store.generationSettings.voicePath, updated.audioPath)
        XCTAssertEqual(try recentTaskStore.load()?.generationSettings.voicePath, updated.audioPath)
    }

    func testDeleteVoicePresetRefreshesPresetList() throws {
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let kept = try voicePresetStore.create(name: "保留", sourceAudioURL: temporaryAudioFile(named: "kept.wav"))
        let deleted = try voicePresetStore.create(name: "删除", sourceAudioURL: temporaryAudioFile(named: "deleted.wav"))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore
        )

        try store.deleteVoicePreset(deleted.id)

        XCTAssertEqual(store.voicePresets.map(\.id), [kept.id])
        XCTAssertEqual(store.voicePresets.map(\.name), ["保留"])
        XCTAssertEqual(store.voicePresets.map(\.audioPath), [kept.audioPath])
        XCTAssertFalse(FileManager.default.fileExists(atPath: deleted.audioPath))
    }

    func testDeletingCurrentVoicePresetClearsGenerationVoicePath() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "voice.wav"))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: recentTaskStore,
            projectLibraryStore: ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore
        )
        store.applyVoicePreset(preset.id)

        try store.deleteVoicePreset(preset.id)

        XCTAssertEqual(store.generationSettings.voicePath, "")
        XCTAssertEqual(try recentTaskStore.load()?.generationSettings.voicePath, "")
    }

    func testDeleteProjectRemovesItFromSavedProjects() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let deletedID = UUID()
        let keptID = UUID()
        try projectLibraryStore.upsert(projectID: deletedID, snapshot: RecentTaskSnapshot(
            sourceText: "要删除",
            segments: [Segment(text: "要删除")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        try projectLibraryStore.upsert(projectID: keptID, snapshot: RecentTaskSnapshot(
            sourceText: "要保留",
            segments: [Segment(text: "要保留")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )

        try store.deleteProject(deletedID)

        XCTAssertEqual(store.savedProjects.map(\.id), [keptID])
    }

    func testDeletingCurrentProjectStartsFreshImportProject() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(projectID: projectID, snapshot: RecentTaskSnapshot(
            sourceText: "当前项目",
            segments: [Segment(text: "当前项目")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        let store = TaskStore(
            runner: FakePythonJobRunner(),
            recentTaskStore: RecentTaskStore(fileURL: temporaryRecentTaskURL()),
            projectLibraryStore: projectLibraryStore
        )
        try store.openProject(projectID)

        try store.deleteProject(projectID)

        XCTAssertNotEqual(store.currentProjectID, projectID)
        XCTAssertEqual(store.sourceText, "")
        XCTAssertEqual(store.segments, [])
        XCTAssertEqual(store.selectedStep, .import)
        XCTAssertTrue(try projectLibraryStore.loadProjects().isEmpty)
    }

    @MainActor
    func testQueuedEventFromCancelledGenerationDoesNotApplyToNextGeneration() {
        let runner = FakePythonJobRunner()
        let store = TaskStore(runner: runner)
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()
        let firstHandler = runner.eventHandlers[0]
        store.cancelGeneration()
        store.startGeneration()

        firstHandler(JobEvent(type: "job_completed", output: "/tmp/stale.wav"))

        XCTAssertEqual(store.phase, .generatingSegments)
        XCTAssertNil(store.finalOutputPath)
    }

    func testSynchronousRunnerStartFailureSavesRecentFailedState() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let store = TaskStore(runner: ThrowingPythonJobRunner(), recentTaskStore: recentTaskStore)
        store.sourceText = "正文"
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()

        let snapshot = try XCTUnwrap(recentTaskStore.load())
        XCTAssertEqual(store.phase, .failed)
        XCTAssertEqual(snapshot.phase, .failed)
    }

    func testJobFailedEventSavesRecentFailedState() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let store = TaskStore(runner: FakePythonJobRunner(), recentTaskStore: recentTaskStore)
        store.sourceText = "正文"
        store.segments = [Segment(text: "第一段。")]

        store.apply(JobEvent(type: "job_failed", message: "backend failed"))

        let snapshot = try XCTUnwrap(recentTaskStore.load())
        XCTAssertEqual(snapshot.phase, .failed)
    }

    func testCancelGenerationSavesRecentCancelledState() throws {
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let store = TaskStore(runner: FakePythonJobRunner(), recentTaskStore: recentTaskStore)
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()
        store.cancelGeneration()

        let snapshot = try XCTUnwrap(recentTaskStore.load())
        XCTAssertEqual(snapshot.phase, .cancelled)
    }

    func testGenerationEventsAfterCancelDoNotChangeCancelledState() {
        let runner = FakePythonJobRunner()
        let store = TaskStore(runner: runner)
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()
        store.cancelGeneration()

        XCTAssertEqual(store.phase, .cancelled)

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1, audio: "/tmp/segment-1.wav"))
        XCTAssertEqual(store.phase, .cancelled)
        XCTAssertEqual(store.completedSegments, 0)
        XCTAssertNil(store.finalOutputPath)

        store.apply(JobEvent(type: "job_completed", output: "/tmp/final.wav"))
        XCTAssertEqual(store.phase, .cancelled)
        XCTAssertEqual(store.completedSegments, 0)
        XCTAssertNil(store.finalOutputPath)

        store.apply(JobEvent(type: "job_failed", message: "late failure"))
        XCTAssertEqual(store.phase, .cancelled)
        XCTAssertEqual(store.completedSegments, 0)
        XCTAssertNil(store.finalOutputPath)
        XCTAssertNil(store.errorMessage)
    }

    func testRestoreNormalizesInFlightGenerationPhases() throws {
        let phases: [GenerationPhase] = [.splitting, .generatingSegments, .concatenating]

        for phase in phases {
            let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
            try recentTaskStore.save(
                RecentTaskSnapshot(
                    sourceText: "正文",
                    segments: [Segment(text: "第一段。")],
                    splitSettings: SplitSettings(),
                    generationSettings: GenerationSettings(),
                    selectedStep: .generate,
                    phase: phase
                )
            )
            let store = TaskStore(runner: FakePythonJobRunner(), recentTaskStore: recentTaskStore)

            store.restoreRecentTask()

            XCTAssertNotEqual(store.phase, .generatingSegments)
            XCTAssertNotEqual(store.phase, .concatenating)
            XCTAssertEqual(store.phase, .idle)
        }
    }

    func testSegmentCompletedPreviewUsesFilteredGenerationSegments() throws {
        let runner = FakePythonJobRunner()
        let recentTaskStore = RecentTaskStore(fileURL: temporaryRecentTaskURL())
        let store = TaskStore(runner: runner, recentTaskStore: recentTaskStore)
        store.segments = [
            Segment(text: ""),
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()
        store.apply(JobEvent(type: "job_started", total: 2))

        XCTAssertEqual(store.currentSegmentPreview, "第一段。")

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1))

        XCTAssertEqual(runner.startedSegments.map(\.text), ["第一段。", "第二段。"])
        XCTAssertEqual(store.completedSegments, 1)
        XCTAssertEqual(store.currentSegmentPreview, "第一段。")

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 2))

        XCTAssertEqual(store.completedSegments, 2)
        XCTAssertEqual(store.currentSegmentPreview, "第二段。")
    }

    func testSegmentCompletedEventsUseOneBasedBackendIndexes() {
        let store = TaskStore()
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]

        store.apply(JobEvent(type: "job_started", total: 2))
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1))

        XCTAssertEqual(store.completedSegments, 1)
        XCTAssertEqual(store.currentSegmentPreview, "第一段。")

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 2))

        XCTAssertEqual(store.completedSegments, 2)
        XCTAssertEqual(store.currentSegmentPreview, "第二段。")
    }

    func testSegmentStartedUpdatesCurrentPreviewWithoutAdvancingCompletedCount() {
        let store = TaskStore()
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]

        store.apply(JobEvent(type: "job_started", total: 2))
        store.apply(JobEvent(type: "segment_started", total: 2, index: 2))

        XCTAssertEqual(store.phase, .generatingSegments)
        XCTAssertEqual(store.completedSegments, 0)
        XCTAssertEqual(store.totalSegments, 2)
        XCTAssertEqual(store.currentSegmentPreview, "第二段。")
    }

    func testGenerationLogsKeepOnlyKeyEventsAndTotalDuration() {
        let store = TaskStore()
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]

        store.apply(JobEvent(type: "job_started", total: 2))
        store.apply(JobEvent(type: "log", message: "Loading model weights"))
        store.apply(JobEvent(type: "segment_started", total: 2, index: 1))
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1, audio: "/tmp/segment-1.wav"))
        store.apply(JobEvent(type: "concat_started", total: 2))
        store.apply(JobEvent(type: "job_completed", output: "/tmp/final.wav"))

        XCTAssertFalse(store.logs.contains("Loading model weights"))
        XCTAssertTrue(store.logs.contains("开始生成：2 段"))
        XCTAssertTrue(store.logs.contains("开始第 1 / 2 段"))
        XCTAssertTrue(store.logs.contains("完成第 1 / 2 段"))
        XCTAssertTrue(store.logs.contains("开始合并音频"))
        XCTAssertTrue(store.logs.contains { $0.hasPrefix("生成完成，总用时 ") })
    }

    func testStartGenerationShowsModelStartupMessageImmediately() {
        let store = TaskStore(runner: FakePythonJobRunner())
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()

        XCTAssertTrue(store.logs.contains("正在启动语音生成模型，启动时间由本机配置决定。"))
    }

    func testGenerationSegmentProgressesTrackCurrentAndCompletedSegments() {
        let store = TaskStore()
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]

        store.apply(JobEvent(type: "job_started", total: 2))
        store.apply(JobEvent(type: "segment_started", total: 2, index: 1))

        XCTAssertEqual(store.generationSegmentProgresses.map(\.status), [.running, .pending])
        XCTAssertEqual(store.generationSegmentProgresses.map(\.progress), [nil, 0])

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1))
        store.apply(JobEvent(type: "segment_started", total: 2, index: 2))

        XCTAssertEqual(store.generationSegmentProgresses.map(\.status), [.completed, .running])
        XCTAssertEqual(store.generationSegmentProgresses.map(\.progress), [1, nil])
    }

    private func temporaryRecentTaskURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("recent-task.json")
    }

    private func temporaryProjectLibraryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("projects.json")
    }

    private func temporaryVoicePresetURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("voice-presets.json")
    }

    private func temporaryAudioFile(named fileName: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName)
        try Data("audio".utf8).write(to: url)
        return url
    }
}

private final class FakePythonJobRunner: PythonJobRunning {
    private(set) var startedSegments: [Segment] = []
    private(set) var eventHandlers: [@MainActor (JobEvent) -> Void] = []
    private(set) var cancelCount = 0

    func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        startedSegments = segments
        eventHandlers.append(onEvent)
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func cancel() {
        cancelCount += 1
    }
}

private final class ThrowingPythonJobRunner: PythonJobRunning {
    func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        throw PythonJobRunnerError.alreadyRunning
    }

    func cancel() { }
}
