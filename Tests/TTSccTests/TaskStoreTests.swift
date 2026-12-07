import AVFoundation
import XCTest
@testable import TTScc

final class TaskStoreTests: XCTestCase {
    func testUnconfiguredBackendChecksDoNotResolveAgainstWorkingDirectory() {
        let store = makeStore()
        store.resetBackendSettingsToDefault()
        let checks = store.backendSettingsChecks()
        for id in ["root", "python", "model", "config", "module"] {
            XCTAssertEqual(checks.first { $0.id == id }?.isPassing, false)
        }
        XCTAssertEqual(checks.first { $0.id == "backend-script" }?.isPassing, true)
        XCTAssertEqual(checks.first { $0.id == "adapter-script" }?.isPassing, true)
    }

    func testSplittingNewTextClearsPreviousGenerationResult() {
        let store = makeStore(runner: FakePythonJobRunner())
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

    func testSavingCurrentProjectUpsertsCurrentProjectIntoLibrary() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )
        store.sourceText = "项目第一行\n第二行"
        store.segments = [Segment(text: "项目第一行")]

        store.saveCurrentProject()

        let projects = try projectLibraryStore.loadProjects()
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects[0].id, store.currentProjectID)
        XCTAssertEqual(projects[0].title, "项目第一行")
        XCTAssertEqual(projects[0].snapshot.sourceText, "项目第一行\n第二行")
    }

    func testSavingCurrentProjectDoesNotPersistEmptyManualSegmentsUntilTheyHaveText() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )
        store.sourceText = "原始文本"
        store.segments = [Segment(text: "已有分段")]

        store.addSegment(after: nil)

        var projects = try projectLibraryStore.loadProjects()
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(store.segments.map(\.text), ["已有分段", ""])
        XCTAssertEqual(projects[0].snapshot.segments.map(\.text), ["已有分段"])

        let emptySegmentID = try XCTUnwrap(store.segments.last?.id)
        store.updateSegment(emptySegmentID, text: "新增内容")

        projects = try projectLibraryStore.loadProjects()
        XCTAssertEqual(projects[0].snapshot.segments.map(\.text), ["已有分段", "新增内容"])
    }

    func testEmptyNewProjectDoesNotAppearInProjectLibrary() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )

        store.startNewProject()

        XCTAssertTrue(try projectLibraryStore.loadProjects().isEmpty)
    }

    func testCurrentProjectContentReflectsPersistableProjectContent() throws {
        let store = makeStore(runner: FakePythonJobRunner())

        XCTAssertFalse(store.hasCurrentProjectContent)

        store.sourceText = "新项目文本"

        XCTAssertTrue(store.hasCurrentProjectContent)
    }

    func testCreatingProjectFromImportedTextSplitsAndPersists() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )
        let previousProjectID = store.currentProjectID
        var splitSettings = SplitSettings()
        splitSettings.minCharacters = 1
        splitSettings.maxCharacters = 5

        store.createProjectFromImportedText("第一段。第二段。", splitSettings: splitSettings)

        XCTAssertNotEqual(store.currentProjectID, previousProjectID)
        XCTAssertEqual(store.sourceText, "第一段。第二段。")
        XCTAssertEqual(store.splitSettings, splitSettings)
        XCTAssertEqual(store.selectedStep, .edit)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertFalse(store.segments.isEmpty)

        let projects = try projectLibraryStore.loadProjects()
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects[0].id, store.currentProjectID)
        XCTAssertEqual(projects[0].snapshot.sourceText, "第一段。第二段。")
        XCTAssertEqual(projects[0].snapshot.selectedStep, .edit)
    }

    func testImportOnlyConfirmsRunningTasksForSavedProject() {
        let store = makeStore()
        store.sourceText = "已保存的项目"
        XCTAssertTrue(store.saveCurrentProject())

        for phase in [GenerationPhase.idle, .awaitingConcat, .completed, .failed, .cancelled] {
            store.phase = phase
            XCTAssertFalse(store.requiresConfirmationBeforeImport, "Unexpected confirmation for \(phase)")
        }
        for phase in [GenerationPhase.generatingSegments, .concatenating] {
            store.phase = phase
            XCTAssertTrue(store.requiresConfirmationBeforeImport)
        }
    }

    func testImportConfirmsOnlyMeaningfulAudioReviewDrafts() {
        let store = makeStore()
        let audio = GeneratedAudio(segmentID: UUID(), ordinal: 1, text: "原文")
        store.generatedAudios = [audio]
        store.audioReviewDraftState.textOverrides[audio.id] = "改稿"
        XCTAssertTrue(store.requiresConfirmationBeforeImport)

        store.audioReviewDraftState.textOverrides[audio.id] = ""
        XCTAssertTrue(store.requiresConfirmationBeforeImport)

        store.audioReviewDraftState.textOverrides[audio.id] = audio.text
        XCTAssertFalse(store.requiresConfirmationBeforeImport)

        store.audioReviewDraftState.insertedDrafts = [
            PendingGeneratedAudioDraft(afterAudioID: audio.id, text: "  ")
        ]
        XCTAssertFalse(store.requiresConfirmationBeforeImport)

        store.audioReviewDraftState.insertedDrafts[0].text = "新增文字"
        store.audioReviewDraftState.insertedDrafts[0].isSelected = false
        XCTAssertTrue(store.requiresConfirmationBeforeImport)
    }

    func testImportPreservesPreviousProjectBeforeCreatingNewOne() throws {
        let library = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(projectLibraryStore: library)
        store.sourceText = "原项目最新内容"
        let oldID = store.currentProjectID

        XCTAssertTrue(store.createProjectFromImportedText("新项目", splitSettings: SplitSettings()))

        XCTAssertNotEqual(store.currentProjectID, oldID)
        XCTAssertEqual(try library.loadProject(oldID)?.snapshot.sourceText, "原项目最新内容")
        XCTAssertEqual(try library.loadProject(store.currentProjectID)?.snapshot.sourceText, "新项目")
        XCTAssertEqual(store.selectedStep, .edit)
    }

    func testImportSaveFailureKeepsCurrentProjectDraftsAndRunningTask() throws {
        let libraryURL = temporaryProjectLibraryURL()
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner, projectLibraryStore: ProjectLibraryStore(fileURL: libraryURL))
        store.sourceText = "必须保留的项目"
        XCTAssertTrue(store.saveCurrentProject())
        // A file in place of the library directory makes writes fail deterministically.
        let directory = libraryURL.deletingLastPathComponent()
        try FileManager.default.removeItem(at: directory)
        try Data("blocked".utf8).write(to: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let oldID = store.currentProjectID
        store.phase = .generatingSegments
        store.audioReviewDraftState.insertedDrafts = [
            PendingGeneratedAudioDraft(afterAudioID: UUID(), text: "保留草稿")
        ]

        XCTAssertFalse(store.createProjectFromImportedText("新项目", splitSettings: SplitSettings()))

        XCTAssertEqual(store.currentProjectID, oldID)
        XCTAssertEqual(store.sourceText, "必须保留的项目")
        XCTAssertEqual(store.phase, .generatingSegments)
        XCTAssertEqual(store.audioReviewDraftState.insertedDrafts.first?.text, "保留草稿")
        XCTAssertEqual(runner.cancelCount, 0)
    }

    func testConfirmedImportCancelsRunningTasksAndClearsOldDrafts() {
        for phase in [GenerationPhase.generatingSegments, .concatenating] {
            let runner = FakePythonJobRunner()
            let store = makeStore(runner: runner)
            store.sourceText = "旧项目"
            store.phase = phase
            store.audioReviewDraftState.insertedDrafts = [
                PendingGeneratedAudioDraft(afterAudioID: UUID(), text: "旧草稿")
            ]

            XCTAssertTrue(store.createProjectFromImportedText("新项目", splitSettings: SplitSettings()))

            XCTAssertEqual(runner.cancelCount, 1)
            XCTAssertEqual(store.phase, .idle)
            XCTAssertFalse(store.requiresConfirmationBeforeImport)
            XCTAssertTrue(store.audioReviewDraftState.insertedDrafts.isEmpty)
        }
    }

    func testNewProjectKeepsDefaultGenerationParametersWhenBackendChanges() throws {
        let backendSettingsStore = BackendSettingsStore(fileURL: temporaryBackendSettingsURL())
        try backendSettingsStore.save(BackendSettings(
            indexTTSRootPath: "/tmp/index-tts-custom",
            modelDirectoryPath: "/tmp/index-tts-custom/models"
        ))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            backendSettingsStore: backendSettingsStore
        )

        store.generationSettings.temperature = 1.4
        store.startNewProject()

        XCTAssertEqual(store.backendSettings.indexTTSRootPath, "/tmp/index-tts-custom")
        XCTAssertEqual(store.backendSettings.defaultModelDirectoryPath, "/tmp/index-tts-custom/models")
        XCTAssertEqual(store.generationSettings.temperature, 1.0)
        XCTAssertEqual(store.generationSettings.device, "auto")
    }

    func testBackendRuntimeUpdatesAndResetPersistIndexTTS25Settings() throws {
        let backendSettingsStore = BackendSettingsStore(fileURL: temporaryBackendSettingsURL())
        let store = makeStore(backendSettingsStore: backendSettingsStore)

        store.updateBackendIndexTTSRootPath(" /tmp/index-tts-2.5 ")
        store.updateBackendModelDirectoryPath(" /tmp/models-2.5 ")

        XCTAssertEqual(store.backendSettings.indexTTSRootPath, "/tmp/index-tts-2.5")
        XCTAssertEqual(store.backendSettings.defaultModelDirectoryPath, "/tmp/models-2.5")
        XCTAssertEqual(try backendSettingsStore.load(), store.backendSettings)
        let module = try XCTUnwrap(store.backendSettingsChecks().first { $0.id == "module" })
        XCTAssertEqual(module.detail, "/tmp/index-tts-2.5/indextts/infer_v2_5.py")

        store.updateBackendIndexTTSRootPath(" ")
        XCTAssertEqual(store.backendSettings.indexTTSRootPath, BackendSettings.default.indexTTSRootPath)
        store.resetBackendSettingsToDefault()
        XCTAssertEqual(try backendSettingsStore.load(), .default)
    }

    func testExistingExternalModelPathSurvivesChecksAndRootChangeUntilDefaultIsSelected() throws {
        let settingsStore = BackendSettingsStore(fileURL: temporaryBackendSettingsURL())
        let settings = BackendSettings(
            indexTTSRootPath: "/tmp/index-tts-2.5",
            modelDirectoryPath: "/Volumes/External/models"
        )
        try settingsStore.save(settings)
        let store = makeStore(backendSettingsStore: settingsStore)

        _ = store.backendSettingsChecks()
        XCTAssertEqual(store.backendSettings, settings)
        XCTAssertEqual(try settingsStore.load(), settings)

        store.updateBackendIndexTTSRootPath("/tmp/new-index-tts")
        XCTAssertEqual(store.backendSettings.defaultModelDirectoryPath, "/Volumes/External/models")
        XCTAssertEqual(try settingsStore.load().modelDirectoryPath, "/Volumes/External/models")

        store.updateBackendModelDirectoryPath("")
        XCTAssertNil(try settingsStore.load().modelDirectoryPath)
        XCTAssertEqual(store.backendSettings.defaultModelDirectoryPath, "/tmp/new-index-tts/checkpoints_25")
    }

    func testStartingNewProjectCancelsRunningGeneration() {
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"
        store.startGeneration()

        store.startNewProject()

        XCTAssertEqual(runner.cancelCount, 1)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertEqual(store.selectedStep, .import)
    }

    func testOpenExistingProjectRestoresSnapshotAndMovesToEditStepWhenNoAudioExists() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: ProjectSnapshot(
                sourceText: "历史项目",
                segments: [Segment(text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .generate,
                phase: .idle,
                completedSegments: 1,
                totalSegments: 1,
                currentSegmentPreview: "历史分段"
            ),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )

        try store.openProject(projectID)

        XCTAssertEqual(store.currentProjectID, projectID)
        XCTAssertEqual(store.sourceText, "历史项目")
        XCTAssertEqual(store.segments.map(\.text), ["历史分段"])
        XCTAssertEqual(store.selectedStep, .edit)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertNil(store.finalOutputPath)
    }

    func testOpenExistingProjectWithGeneratedAudioMovesToGenerateStep() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        let segmentID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: ProjectSnapshot(
                sourceText: "历史项目",
                segments: [Segment(id: segmentID, text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .edit,
                phase: .awaitingConcat,
                completedSegments: 1,
                totalSegments: 1,
                currentSegmentPreview: "历史分段",
                generatedAudios: [
                    GeneratedAudio(
                        segmentID: segmentID,
                        ordinal: 1,
                        text: "历史分段",
                        audioPath: "/tmp/segment.wav",
                        isSelected: true,
                        status: .completed
                    )
                ]
            ),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )

        try store.openProject(projectID)

        XCTAssertEqual(store.selectedStep, .generate)
        XCTAssertEqual(store.generatedAudios.count, 1)
    }

    func testOpenExistingProjectWithFinalOutputMovesToGenerateStep() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: ProjectSnapshot(
                sourceText: "历史项目",
                segments: [Segment(text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .edit,
                phase: .completed,
                completedSegments: 1,
                totalSegments: 1,
                currentSegmentPreview: "历史分段",
                finalOutputPath: "/tmp/final.wav"
            ),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )

        try store.openProject(projectID)

        XCTAssertEqual(store.selectedStep, .generate)
        XCTAssertEqual(store.finalOutputPath, "/tmp/final.wav")
    }

    func testOpeningExistingProjectCancelsRunningGeneration() throws {
        let runner = FakePythonJobRunner()
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(
            projectID: projectID,
            snapshot: ProjectSnapshot(
                sourceText: "历史项目",
                segments: [Segment(text: "历史分段")],
                splitSettings: SplitSettings(),
                generationSettings: GenerationSettings(),
                selectedStep: .edit,
                phase: .idle
            )
        )
        let store = makeStore(
            runner: runner,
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
        let store = makeStore(
            runner: FakePythonJobRunner(),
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

    func testApplyVoicePresetUpdatesGenerationVoicePathAndSavesCurrentProject() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "voice.wav"))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore,
            voicePresetStore: voicePresetStore
        )
        store.sourceText = "正文"

        store.applyVoicePreset(preset.id)

        XCTAssertEqual(store.generationSettings.voicePath, preset.audioPath)
        XCTAssertEqual(try projectLibraryStore.loadProjects().first?.snapshot.generationSettings.voicePath, preset.audioPath)
    }

    func testUpdateVoicePresetRefreshesCurrentVoicePathWhenCurrentPresetChangesAudio() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "old.wav"))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore,
            voicePresetStore: voicePresetStore
        )
        store.sourceText = "正文"
        store.applyVoicePreset(preset.id)

        let updated = try store.updateVoicePreset(
            preset.id,
            name: "新旁白",
            sourceAudioURL: temporaryAudioFile(named: "new.wav")
        )

        XCTAssertEqual(store.generationSettings.voicePath, updated.audioPath)
        XCTAssertEqual(try projectLibraryStore.loadProjects().first?.snapshot.generationSettings.voicePath, updated.audioPath)
    }

    func testDeleteVoicePresetRefreshesPresetList() throws {
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let kept = try voicePresetStore.create(name: "保留", sourceAudioURL: temporaryAudioFile(named: "kept.wav"))
        let deleted = try voicePresetStore.create(name: "删除", sourceAudioURL: temporaryAudioFile(named: "deleted.wav"))
        let store = makeStore(
            runner: FakePythonJobRunner(),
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
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "voice.wav"))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore,
            voicePresetStore: voicePresetStore
        )
        store.sourceText = "正文"
        store.applyVoicePreset(preset.id)

        try store.deleteVoicePreset(preset.id)

        XCTAssertEqual(store.generationSettings.voicePath, "")
        XCTAssertEqual(try projectLibraryStore.loadProjects().first?.snapshot.generationSettings.voicePath, "")
    }

    func testClearingSelectedVoicePresetKeepsVoicePresetInLibrary() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let voicePresetStore = VoicePresetStore(fileURL: temporaryVoicePresetURL())
        let preset = try voicePresetStore.create(name: "旁白", sourceAudioURL: temporaryAudioFile(named: "voice.wav"))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore,
            voicePresetStore: voicePresetStore
        )
        store.sourceText = "正文"
        store.applyVoicePreset(preset.id)

        store.clearSelectedVoicePreset()

        XCTAssertEqual(store.generationSettings.voicePath, "")
        XCTAssertEqual(store.voicePresets.map(\.id), [preset.id])
        XCTAssertTrue(FileManager.default.fileExists(atPath: preset.audioPath))
        XCTAssertEqual(try projectLibraryStore.loadProjects().first?.snapshot.generationSettings.voicePath, "")
    }

    func testDeleteProjectRemovesItFromSavedProjects() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let deletedID = UUID()
        let keptID = UUID()
        try projectLibraryStore.upsert(projectID: deletedID, snapshot: ProjectSnapshot(
            sourceText: "要删除",
            segments: [Segment(text: "要删除")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        try projectLibraryStore.upsert(projectID: keptID, snapshot: ProjectSnapshot(
            sourceText: "要保留",
            segments: [Segment(text: "要保留")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore
        )

        try store.deleteProject(deletedID)

        XCTAssertEqual(store.savedProjects.map(\.id), [keptID])
    }

    func testDeletingCurrentProjectStartsFreshImportProject() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectID = UUID()
        try projectLibraryStore.upsert(projectID: projectID, snapshot: ProjectSnapshot(
            sourceText: "当前项目",
            segments: [Segment(text: "当前项目")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .edit,
            phase: .idle
        ))
        let store = makeStore(
            runner: FakePythonJobRunner(),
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
        let store = makeStore(runner: runner)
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

    func testSynchronousRunnerStartFailureSavesFailedProjectState() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(runner: ThrowingPythonJobRunner(), projectLibraryStore: projectLibraryStore)
        store.sourceText = "正文"
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()

        let snapshot = try XCTUnwrap(projectLibraryStore.loadProjects().first?.snapshot)
        XCTAssertEqual(store.phase, .failed)
        XCTAssertEqual(snapshot.phase, .failed)
    }

    func testJobFailedEventSavesFailedProjectState() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(runner: FakePythonJobRunner(), projectLibraryStore: projectLibraryStore)
        store.sourceText = "正文"
        store.segments = [Segment(text: "第一段。")]

        store.apply(JobEvent(type: "job_failed", message: "backend failed"))

        let snapshot = try XCTUnwrap(projectLibraryStore.loadProjects().first?.snapshot)
        XCTAssertEqual(snapshot.phase, .failed)
    }

    func testCancelGenerationSavesCancelledProjectState() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(runner: FakePythonJobRunner(), projectLibraryStore: projectLibraryStore)
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.generationSettings.outputPath = "/tmp/output.wav"

        store.startGeneration()
        store.cancelGeneration()

        let snapshot = try XCTUnwrap(projectLibraryStore.loadProjects().first?.snapshot)
        XCTAssertEqual(snapshot.phase, .cancelled)
        XCTAssertEqual(snapshot.generatedAudios.map(\.status), [.pending])
    }

    func testCancellationKeepsCompletedAudioAndClearsRunningStateAfterReopening() throws {
        let library = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let store = makeStore(runner: FakePythonJobRunner(), projectLibraryStore: library)
        store.segments = [Segment(text: "第一段。"), Segment(text: "第二段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.startGeneration()
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1, audio: "/tmp/first.wav"))
        store.cancelGeneration()

        XCTAssertEqual(store.generatedAudios.map(\.status), [.completed, .pending])
        XCTAssertEqual(store.generatedAudios.first?.audioPath, "/tmp/first.wav")
        let saved = try XCTUnwrap(library.loadProjects().first)
        let restored = makeStore(runner: FakePythonJobRunner(), projectLibraryStore: library)
        try restored.openProject(saved.id)
        XCTAssertEqual(restored.generatedAudios.map(\.status), [.completed, .pending])
    }

    func testGenerationEventsAfterCancelDoNotChangeCancelledState() {
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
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

    func testOpenExistingProjectNormalizesInFlightGenerationPhases() throws {
        let phases: [GenerationPhase] = [.splitting, .generatingSegments, .concatenating]

        for phase in phases {
            let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
            let projectID = UUID()
            try projectLibraryStore.upsert(
                projectID: projectID,
                snapshot: ProjectSnapshot(
                    sourceText: "正文",
                    segments: [Segment(text: "第一段。")],
                    splitSettings: SplitSettings(),
                    generationSettings: GenerationSettings(),
                    selectedStep: .generate,
                    phase: phase
                )
            )
            let store = makeStore(runner: FakePythonJobRunner(), projectLibraryStore: projectLibraryStore)

            try store.openProject(projectID)

            XCTAssertNotEqual(store.phase, .generatingSegments)
            XCTAssertNotEqual(store.phase, .concatenating)
            XCTAssertEqual(store.phase, .idle)
        }
    }

    func testSegmentCompletedPreviewUsesFilteredGenerationSegments() throws {
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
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
        let store = makeStore()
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
        let store = makeStore()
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
        let store = makeStore()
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
        let store = makeStore(runner: FakePythonJobRunner())
        store.segments = [Segment(text: "第一段。")]
        store.generationSettings.voicePath = "/tmp/voice.wav"

        store.startGeneration()

        XCTAssertTrue(store.logs.contains("正在启动语音生成模型，启动时间由本机配置决定。"))
    }

    func testSegmentGenerationCompletionStoresGeneratedAudiosAndWaitsForConcatenation() {
        let store = makeStore(runner: FakePythonJobRunner())
        store.segments = [
            Segment(text: "第一段。"),
            Segment(text: "第二段。")
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"

        store.startGeneration()
        store.apply(JobEvent(type: "job_started", total: 2))
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1, audio: "/tmp/segment-1.wav"))
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 2, audio: "/tmp/segment-2.wav"))
        store.apply(JobEvent(type: "segments_completed", total: 2))

        XCTAssertEqual(store.phase, .awaitingConcat)
        XCTAssertEqual(store.completedSegments, 2)
        XCTAssertNil(store.finalOutputPath)
        XCTAssertEqual(store.generatedAudios.map(\.text), ["第一段。", "第二段。"])
        XCTAssertEqual(store.generatedAudios.map(\.audioPath), ["/tmp/segment-1.wav", "/tmp/segment-2.wav"])
        XCTAssertEqual(store.generatedAudios.map(\.isSelected), [true, true])
        XCTAssertEqual(store.generatedAudios.map(\.status), [.completed, .completed])
    }

    func testStartConcatenationUsesSelectedGeneratedAudios() {
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.generatedAudios = [
            GeneratedAudio(segmentID: UUID(), ordinal: 1, text: "第一段。", audioPath: "/tmp/segment-1.wav", isSelected: true, status: .completed),
            GeneratedAudio(segmentID: UUID(), ordinal: 2, text: "第二段。", audioPath: "/tmp/segment-2.wav", isSelected: false, status: .completed),
            GeneratedAudio(segmentID: UUID(), ordinal: 3, text: "第三段。", audioPath: "/tmp/segment-3.wav", isSelected: true, status: .completed)
        ]
        store.phase = .awaitingConcat

        store.startConcatenation()

        XCTAssertEqual(runner.concatenatedAudioPaths, ["/tmp/segment-1.wav", "/tmp/segment-3.wav"])
        XCTAssertEqual(store.phase, .concatenating)
    }

    func testSetAllGeneratedAudioSelectionOnlyUpdatesCompletedAudiosWithFiles() {
        let store = makeStore(runner: FakePythonJobRunner())
        store.generatedAudios = [
            GeneratedAudio(segmentID: UUID(), ordinal: 1, text: "第一段。", audioPath: "/tmp/segment-1.wav", isSelected: false, status: .completed),
            GeneratedAudio(segmentID: UUID(), ordinal: 2, text: "第二段。", audioPath: nil, isSelected: false, status: .completed),
            GeneratedAudio(segmentID: UUID(), ordinal: 3, text: "第三段。", audioPath: "/tmp/segment-3.wav", isSelected: false, status: .pending),
            GeneratedAudio(segmentID: UUID(), ordinal: 4, text: "第四段。", audioPath: "/tmp/segment-4.wav", isSelected: false, status: .completed)
        ]

        store.setAllGeneratedAudioSelection(true)

        XCTAssertEqual(store.generatedAudios.map(\.isSelected), [true, false, false, true])

        store.setAllGeneratedAudioSelection(false)

        XCTAssertEqual(store.generatedAudios.map(\.isSelected), [false, false, false, false])
    }

    func testRefreshingGeneratedAudioWaveformStoresPeaksAndSourceTimestamp() throws {
        let audioURL = try temporaryWaveFile(named: "segment.wav")
        let store = makeStore(runner: FakePythonJobRunner())
        store.generatedAudios = [
            GeneratedAudio(segmentID: UUID(), ordinal: 1, text: "第一段。", audioPath: audioURL.path, isSelected: true, status: .completed)
        ]

        try store.refreshGeneratedAudioWaveform(store.generatedAudios[0].id, targetSampleCount: 8)

        XCTAssertEqual(store.generatedAudios[0].waveformPeaks.count, 8)
        XCTAssertNotNil(store.generatedAudios[0].waveformSourceModifiedAt)
    }

    func testRegeneratingGeneratedAudioClearsPreviousWaveformCache() {
        let segmentID = UUID()
        let store = makeStore(runner: FakePythonJobRunner())
        store.segments = [Segment(id: segmentID, text: "第一段。")]
        store.generatedAudios = [
            GeneratedAudio(
                segmentID: segmentID,
                ordinal: 1,
                text: "第一段。",
                audioPath: "/tmp/old.wav",
                isSelected: true,
                status: .completed,
                waveformPeaks: [0.1, 0.2],
                waveformSourceModifiedAt: Date(timeIntervalSince1970: 100)
            )
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"

        store.regenerateGeneratedAudio(store.generatedAudios[0].id)

        XCTAssertTrue(store.generatedAudios[0].waveformPeaks.isEmpty)
        XCTAssertNil(store.generatedAudios[0].waveformSourceModifiedAt)
    }

    func testRegeneratingGeneratedAudioWithReplacementTextCommitsTextBeforeStarting() {
        let segmentID = UUID()
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.segments = [Segment(id: segmentID, text: "旧文本。")]
        store.generatedAudios = [
            GeneratedAudio(segmentID: segmentID, ordinal: 1, text: "旧文本。", audioPath: "/tmp/old.wav", isSelected: true, status: .completed)
        ]
        store.finalOutputPath = "/tmp/final.wav"
        store.phase = .completed
        store.generationSettings.voicePath = "/tmp/voice.wav"

        store.regenerateGeneratedAudio(store.generatedAudios[0].id, replacementText: "新文本。")

        XCTAssertEqual(store.segments.map(\.text), ["新文本。"])
        XCTAssertEqual(store.generatedAudios.map(\.text), ["新文本。"])
        XCTAssertEqual(store.generatedAudios.map(\.status), [.running])
        XCTAssertNil(store.finalOutputPath)

        XCTAssertEqual(runner.startedSegments.map(\.text), ["新文本。"])
    }

    func testRegeneratingSelectedGeneratedAudiosPreservesUnselectedAudioAndMapsEvents() {
        let firstSegmentID = UUID()
        let secondSegmentID = UUID()
        let thirdSegmentID = UUID()
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.segments = [
            Segment(id: firstSegmentID, text: "第一段。"),
            Segment(id: secondSegmentID, text: "第二段。"),
            Segment(id: thirdSegmentID, text: "第三段。")
        ]
        store.generatedAudios = [
            GeneratedAudio(segmentID: firstSegmentID, ordinal: 1, text: "第一段。", audioPath: "/tmp/first-old.wav", isSelected: true, status: .completed),
            GeneratedAudio(segmentID: secondSegmentID, ordinal: 2, text: "第二段。", audioPath: "/tmp/second-kept.wav", isSelected: false, status: .completed),
            GeneratedAudio(segmentID: thirdSegmentID, ordinal: 3, text: "第三段。", audioPath: "/tmp/third-old.wav", isSelected: true, status: .completed)
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.finalOutputPath = "/tmp/final.wav"
        store.phase = .completed

        store.regenerateSelectedGeneratedAudios()

        XCTAssertEqual(runner.startedSegments.map(\.text), ["第一段。", "第三段。"])
        XCTAssertEqual(store.generatedAudios.map(\.status), [.running, .completed, .pending])
        XCTAssertEqual(store.generatedAudios[1].audioPath, "/tmp/second-kept.wav")
        XCTAssertNil(store.finalOutputPath)
        XCTAssertEqual(store.totalSegments, 2)

        store.apply(JobEvent(type: "segment_completed", total: 2, index: 1, audio: "/tmp/first-new.wav"))
        store.apply(JobEvent(type: "segment_completed", total: 2, index: 2, audio: "/tmp/third-new.wav"))
        store.apply(JobEvent(type: "segments_completed", total: 2))

        XCTAssertEqual(
            store.generatedAudios.map(\.audioPath),
            ["/tmp/first-new.wav", "/tmp/second-kept.wav", "/tmp/third-new.wav"]
        )
        XCTAssertEqual(store.generatedAudios.map(\.status), [.completed, .completed, .completed])
        XCTAssertEqual(store.phase, .awaitingConcat)
    }

    func testSelectedRegenerationUsesEditedTextAndCommitsSelectedInsertedDraft() {
        let firstSegmentID = UUID()
        let secondSegmentID = UUID()
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.segments = [
            Segment(id: firstSegmentID, text: "第一段旧文本。"),
            Segment(id: secondSegmentID, text: "第二段保留。")
        ]
        store.generatedAudios = [
            GeneratedAudio(segmentID: firstSegmentID, ordinal: 1, text: "第一段旧文本。", audioPath: "/tmp/first-old.wav", isSelected: true, status: .completed),
            GeneratedAudio(segmentID: secondSegmentID, ordinal: 2, text: "第二段保留。", audioPath: "/tmp/second-kept.wav", isSelected: false, status: .completed)
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"

        let request = GeneratedAudioRegenerationRequest(
            textOverrides: [store.generatedAudios[0].id: "第一段新文本。"],
            insertedDrafts: [
                PendingGeneratedAudioDraft(
                    afterAudioID: store.generatedAudios[0].id,
                    text: "新增段落。"
                )
            ]
        )

        XCTAssertTrue(store.regenerateSelectedGeneratedAudios(request: request))

        XCTAssertEqual(runner.startedSegments.map(\.text), ["第一段新文本。", "新增段落。"])
        XCTAssertEqual(store.segments.map(\.text), ["第一段新文本。", "新增段落。", "第二段保留。"])
        XCTAssertEqual(store.generatedAudios.map(\.text), ["第一段新文本。", "新增段落。", "第二段保留。"])
        XCTAssertEqual(store.generatedAudios.map(\.isSelected), [true, true, false])
        XCTAssertEqual(store.generatedAudios[2].audioPath, "/tmp/second-kept.wav")
        XCTAssertEqual(store.totalSegments, 2)
    }

    func testCommitInsertedGeneratedAudioOnlyPersistsNonEmptyText() {
        let firstID = UUID()
        let secondID = UUID()
        let runner = FakePythonJobRunner()
        let store = makeStore(runner: runner)
        store.segments = [
            Segment(id: firstID, text: "第一段。"),
            Segment(id: secondID, text: "第二段。")
        ]
        store.generatedAudios = [
            GeneratedAudio(segmentID: firstID, ordinal: 1, text: "第一段。", audioPath: "/tmp/first.wav", isSelected: true, status: .completed),
            GeneratedAudio(segmentID: secondID, ordinal: 2, text: "第二段。", audioPath: "/tmp/second.wav", isSelected: true, status: .completed)
        ]
        store.generationSettings.voicePath = "/tmp/voice.wav"
        store.finalOutputPath = "/tmp/final.wav"
        store.phase = .completed

        XCTAssertNil(store.commitInsertedGeneratedAudio(after: store.generatedAudios[0].id, text: "   "))
        XCTAssertEqual(store.segments.map(\.text), ["第一段。", "第二段。"])
        XCTAssertEqual(store.generatedAudios.map(\.text), ["第一段。", "第二段。"])
        XCTAssertEqual(store.phase, .completed)

        let insertedID = store.commitInsertedGeneratedAudio(after: store.generatedAudios[0].id, text: "新增一段。")

        XCTAssertEqual(store.segments.map(\.text), ["第一段。", "新增一段。", "第二段。"])
        XCTAssertEqual(store.generatedAudios.map(\.text), ["第一段。", "新增一段。", "第二段。"])
        XCTAssertEqual(store.generatedAudios.map(\.ordinal), [1, 2, 3])
        XCTAssertEqual(store.generatedAudios.map(\.status), [.completed, .pending, .completed])
        XCTAssertEqual(store.generatedAudios[1].audioPath, nil)
        XCTAssertNil(store.finalOutputPath)
        XCTAssertEqual(store.phase, .awaitingConcat)

        XCTAssertNotNil(insertedID)
        store.regenerateGeneratedAudio(insertedID!)
        XCTAssertEqual(runner.startedSegments.map(\.text), ["新增一段。"])
    }

    func testDeletingGeneratedAudioRemovesMatchingSegmentAndAudioFile() throws {
        let segmentID = UUID()
        let keptID = UUID()
        let audioURL = try temporaryAudioFile(named: "segment.wav")
        let store = makeStore(runner: FakePythonJobRunner())
        store.segments = [
            Segment(id: segmentID, text: "删除这一段。"),
            Segment(id: keptID, text: "保留这一段。")
        ]
        store.generatedAudios = [
            GeneratedAudio(segmentID: segmentID, ordinal: 1, text: "删除这一段。", audioPath: audioURL.path, isSelected: true, status: .completed),
            GeneratedAudio(segmentID: keptID, ordinal: 2, text: "保留这一段。", audioPath: nil, isSelected: true, status: .pending)
        ]

        try store.deleteGeneratedAudio(store.generatedAudios[0].id)

        XCTAssertEqual(store.segments.map(\.id), [keptID])
        XCTAssertEqual(store.generatedAudios.map(\.segmentID), [keptID])
        XCTAssertEqual(store.generatedAudios.map(\.ordinal), [1])
        XCTAssertFalse(FileManager.default.fileExists(atPath: audioURL.path))
    }

    func testDeletingProjectRemovesManagedAudioDirectory() throws {
        let projectLibraryStore = ProjectLibraryStore(fileURL: temporaryProjectLibraryURL())
        let projectStorageDirectory = temporaryDirectory()
        let projectID = UUID()
        let projectAudioDirectory = projectStorageDirectory
            .appendingPathComponent(projectID.uuidString, isDirectory: true)
            .appendingPathComponent("audio", isDirectory: true)
        try FileManager.default.createDirectory(at: projectAudioDirectory, withIntermediateDirectories: true)
        let audioURL = projectAudioDirectory.appendingPathComponent("segment.wav")
        try Data("audio".utf8).write(to: audioURL)
        try projectLibraryStore.upsert(projectID: projectID, snapshot: ProjectSnapshot(
            sourceText: "项目",
            segments: [Segment(text: "项目")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            selectedStep: .generate,
            phase: .awaitingConcat,
            generatedAudios: [
                GeneratedAudio(segmentID: UUID(), ordinal: 1, text: "项目", audioPath: audioURL.path, isSelected: true, status: .completed)
            ]
        ))
        let store = makeStore(
            runner: FakePythonJobRunner(),
            projectLibraryStore: projectLibraryStore,
            projectStorageDirectory: projectStorageDirectory
        )

        try store.deleteProject(projectID)

        XCTAssertFalse(FileManager.default.fileExists(atPath: projectStorageDirectory.appendingPathComponent(projectID.uuidString).path))
    }

    private func makeStore(
        runner: any PythonJobRunning = FakePythonJobRunner(),
        projectLibraryStore: ProjectLibraryStore? = nil,
        voicePresetStore: VoicePresetStore? = nil,
        backendSettingsStore: BackendSettingsStore? = nil,
        projectStorageDirectory: URL? = nil
    ) -> TaskStore {
        TaskStore(
            runner: runner,
            projectLibraryStore: projectLibraryStore ?? ProjectLibraryStore(fileURL: temporaryProjectLibraryURL()),
            voicePresetStore: voicePresetStore ?? VoicePresetStore(fileURL: temporaryVoicePresetURL()),
            backendSettingsStore: backendSettingsStore ?? BackendSettingsStore(fileURL: temporaryBackendSettingsURL()),
            projectStorageDirectory: projectStorageDirectory ?? temporaryDirectory()
        )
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

    private func temporaryBackendSettingsURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("backend-settings.json")
    }

    private func temporaryAudioFile(named fileName: String) throws -> URL {
        let directory = temporaryDirectory()
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName)
        try Data("audio".utf8).write(to: url)
        return url
    }

    private func temporaryWaveFile(named fileName: String) throws -> URL {
        let directory = temporaryDirectory()
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(fileName)
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 44_100,
            channels: 1,
            interleaved: false
        )!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let values: [Float] = [0, 0.2, 0.4, 0.8, -0.8, -0.4, -0.2, 0]
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(values.count))!
        buffer.frameLength = AVAudioFrameCount(values.count)
        let channel = buffer.floatChannelData![0]
        for (index, value) in values.enumerated() {
            channel[index] = value
        }
        try file.write(from: buffer)
        return url
    }

    private func temporaryDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }
}

private final class FakePythonJobRunner: PythonJobRunning {
    private(set) var startedSegments: [Segment] = []
    private(set) var concatenatedAudioPaths: [String] = []
    private(set) var eventHandlers: [@MainActor (JobEvent) -> Void] = []
    private(set) var cancelCount = 0

    func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        startedSegments = segments
        eventHandlers.append(onEvent)
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func startConcatenation(
        audioPaths: [String],
        splitSettings: SplitSettings,
        outputURL: URL,
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        concatenatedAudioPaths = audioPaths
        eventHandlers.append(onEvent)
        return suppliedWorkDirectory ?? FileManager.default.temporaryDirectory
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
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        throw PythonJobRunnerError.alreadyRunning
    }

    func startConcatenation(
        audioPaths: [String],
        splitSettings: SplitSettings,
        outputURL: URL,
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        throw PythonJobRunnerError.alreadyRunning
    }

    func cancel() { }
}
