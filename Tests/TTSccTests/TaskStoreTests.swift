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

    private func temporaryRecentTaskURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("recent-task.json")
    }
}

private final class FakePythonJobRunner: PythonJobRunning {
    private(set) var startedSegments: [Segment] = []
    private(set) var eventHandlers: [@MainActor (JobEvent) -> Void] = []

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

    func cancel() { }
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
