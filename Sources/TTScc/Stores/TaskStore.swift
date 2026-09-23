import Observation
import Foundation

public struct GenerationSegmentProgress: Identifiable, Equatable {
    public enum Status: Equatable {
        case pending
        case running
        case completed
    }

    public let id: Segment.ID
    public let ordinal: Int
    public let text: String
    public let status: Status
    public let progress: Double?
}

@Observable
public final class TaskStore {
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
    var audioReviewDraftState: AudioReviewDraftState
    public var logs: [String]
    public var finalOutputPath: String?
    public var errorMessage: String?
    public var backendSettings: BackendSettings
    public private(set) var currentSegmentIndex: Int?
    public private(set) var currentProjectID: UUID
    public private(set) var savedProjects: [SavedProject]
    public private(set) var voicePresets: [VoicePreset]

    public var hasCurrentProjectContent: Bool {
        makeSnapshot().hasProjectContent
    }

    public var hasUnsavedAudioReviewDrafts: Bool {
        generatedAudios.contains { audio in
            guard let text = audioReviewDraftState.textOverrides[audio.id] else { return false }
            return text != audio.text
        } || audioReviewDraftState.insertedDrafts.contains {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public var requiresConfirmationBeforeImport: Bool {
        phase == .generatingSegments || phase == .concatenating || hasUnsavedAudioReviewDrafts
    }

    @ObservationIgnored private let runner: any PythonJobRunning
    @ObservationIgnored private let projectLibraryStore: ProjectLibraryStore
    @ObservationIgnored private let voicePresetStore: VoicePresetStore
    @ObservationIgnored private let backendSettingsStore: BackendSettingsStore
    @ObservationIgnored private let projectStorageDirectory: URL
    @ObservationIgnored private var activeGenerationSegments: [Segment]?
    @ObservationIgnored private var activeRegenerationAudioID: GeneratedAudio.ID?
    @ObservationIgnored private var activeSelectedRegenerationAudioIDs: [GeneratedAudio.ID]?
    @ObservationIgnored private var activeGenerationID: UUID?
    @ObservationIgnored private var generationStartedAt: Date?
    @ObservationIgnored private var isIgnoringGenerationEvents = false

    public init(
        runner: any PythonJobRunning = PythonJobRunner(),
        projectLibraryStore: ProjectLibraryStore = ProjectLibraryStore(),
        voicePresetStore: VoicePresetStore = VoicePresetStore(),
        backendSettingsStore: BackendSettingsStore = BackendSettingsStore(),
        projectStorageDirectory: URL? = nil
    ) {
        let loadedBackendSettings = (try? backendSettingsStore.load()) ?? .default
        self.sourceText = ""
        self.segments = []
        self.splitSettings = SplitSettings()
        self.generationSettings = GenerationSettings()
        self.selectedStep = .import
        self.phase = .idle
        self.completedSegments = 0
        self.totalSegments = 0
        self.currentSegmentPreview = ""
        self.generatedAudios = []
        self.audioReviewDraftState = AudioReviewDraftState()
        self.logs = []
        self.finalOutputPath = nil
        self.errorMessage = nil
        self.backendSettings = loadedBackendSettings
        self.currentSegmentIndex = nil
        self.currentProjectID = UUID()
        self.savedProjects = []
        self.voicePresets = []
        self.runner = runner
        self.projectLibraryStore = projectLibraryStore
        self.voicePresetStore = voicePresetStore
        self.backendSettingsStore = backendSettingsStore
        self.projectStorageDirectory = projectStorageDirectory ?? AppPaths.projectStorageDirectory
        refreshSavedProjects()
        refreshVoicePresets()
    }

    public func startNewProject() {
        cancelActiveGenerationIfNeeded()
        sourceText = ""
        segments = []
        splitSettings = SplitSettings()
        generationSettings = defaultGenerationSettings()
        selectedStep = .import
        phase = .idle
        completedSegments = 0
        totalSegments = 0
        currentSegmentPreview = ""
        generatedAudios = []
        audioReviewDraftState = AudioReviewDraftState()
        logs = []
        finalOutputPath = nil
        errorMessage = nil
        currentSegmentIndex = nil
        currentProjectID = UUID()
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationID = nil
        generationStartedAt = nil
        isIgnoringGenerationEvents = false
        saveCurrentProject()
    }

    @discardableResult
    public func createProjectFromImportedText(_ text: String, splitSettings: SplitSettings) -> Bool {
        // Preserve the current project before replacing its in-memory state.
        guard saveCurrentProject() else { return false }
        startNewProject()
        sourceText = text
        self.splitSettings = splitSettings
        splitSourceText()
        return true
    }

    public func refreshSavedProjects() {
        do {
            savedProjects = try projectLibraryStore.loadProjects()
        } catch {
            appendLog("Failed to load projects: \(error.localizedDescription)")
            savedProjects = []
        }
    }

    public func refreshVoicePresets() {
        do {
            voicePresets = try voicePresetStore.loadPresets()
        } catch {
            appendLog("Failed to load voice presets: \(error.localizedDescription)")
            voicePresets = []
        }
    }

    public func updateBackendIndexTTSRootPath(_ path: String) {
        let normalizedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        let oldDerivedModelDirectory = backendSettings.derivedModelDirectoryPath
        backendSettings.indexTTSRootPath = normalizedPath.isEmpty ? AppPaths.defaultIndexTTSRoot.path : normalizedPath
        if backendSettings.modelDirectoryPath == oldDerivedModelDirectory {
            backendSettings.modelDirectoryPath = nil
        }
        saveBackendSettings()
        saveCurrentProject()
    }

    public func updateBackendModelDirectoryPath(_ path: String) {
        let normalizedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        backendSettings.modelDirectoryPath = normalizedPath.isEmpty || normalizedPath == backendSettings.derivedModelDirectoryPath
            ? nil
            : normalizedPath
        saveBackendSettings()
        saveCurrentProject()
    }

    public func resetBackendSettingsToDefault() {
        backendSettings = .default
        saveBackendSettings()
        saveCurrentProject()
    }

    public func resetGenerationParameters() {
        let voicePath = generationSettings.voicePath
        let outputPath = generationSettings.outputPath
        generationSettings = GenerationSettings()
        generationSettings.voicePath = voicePath
        generationSettings.outputPath = outputPath
        splitSettings.silenceMilliseconds = SplitSettings().silenceMilliseconds
        saveCurrentProject()
    }

    public func backendSettingsChecks() -> [BackendSettingsCheck] {
        let fileManager = FileManager.default
        let rootPath = backendSettings.indexTTSRootPath
        let pythonPath = backendSettings.indexTTSPythonPath
        let modelDirectoryPath = backendSettings.defaultModelDirectoryPath
        let backendScriptPath = AppPaths.backendScript.path
        let adapterScriptPath = AppPaths.backendAdapterScript.path
        let configPath = URL(fileURLWithPath: modelDirectoryPath, isDirectory: true)
            .appendingPathComponent(backendSettings.expectedConfigFilename)
            .path
        let moduleFilename = "infer_v2_5.py"
        let modulePath = URL(fileURLWithPath: rootPath, isDirectory: true)
            .appendingPathComponent("indextts", isDirectory: true)
            .appendingPathComponent(moduleFilename)
            .path

        return [
            BackendSettingsCheck(
                id: "root",
                title: "IndexTTS 目录",
                detail: rootPath,
                isPassing: fileManager.fileExists(atPath: rootPath)
            ),
            BackendSettingsCheck(
                id: "python",
                title: "Python",
                detail: pythonPath,
                isPassing: fileManager.isExecutableFile(atPath: pythonPath)
            ),
            BackendSettingsCheck(
                id: "model",
                title: "默认模型目录",
                detail: modelDirectoryPath,
                isPassing: fileManager.fileExists(atPath: modelDirectoryPath)
            ),
            BackendSettingsCheck(
                id: "config",
                title: "模型配置",
                detail: configPath,
                isPassing: fileManager.fileExists(atPath: configPath)
            ),
            BackendSettingsCheck(
                id: "module",
                title: "IndexTTS 2.5 模块",
                detail: modulePath,
                isPassing: fileManager.fileExists(atPath: modulePath)
            ),
            BackendSettingsCheck(
                id: "adapter-script",
                title: "IndexTTS 适配器",
                detail: adapterScriptPath,
                isPassing: fileManager.fileExists(atPath: adapterScriptPath)
            ),
            BackendSettingsCheck(
                id: "backend-script",
                title: "后端脚本",
                detail: backendScriptPath,
                isPassing: fileManager.fileExists(atPath: backendScriptPath)
            )
        ]
    }

    @discardableResult
    public func createVoicePreset(named name: String, sourceAudioURL: URL) throws -> VoicePreset {
        let preset = try voicePresetStore.create(name: name, sourceAudioURL: sourceAudioURL)
        refreshVoicePresets()
        return preset
    }

    @discardableResult
    public func updateVoicePreset(_ presetID: UUID, name: String, sourceAudioURL: URL? = nil) throws -> VoicePreset {
        let oldPreset = voicePresets.first { $0.id == presetID }
        let preset = try voicePresetStore.update(presetID: presetID, name: name, sourceAudioURL: sourceAudioURL)
        refreshVoicePresets()

        if generationSettings.voicePath == oldPreset?.audioPath || generationSettings.voicePath == preset.audioPath {
            generationSettings.voicePath = preset.audioPath
            saveCurrentProject()
        }

        return preset
    }

    public func applyVoicePreset(_ presetID: UUID) {
        guard let preset = voicePresets.first(where: { $0.id == presetID }) else { return }
        generationSettings.voicePath = preset.audioPath
        saveCurrentProject()
    }

    public func clearSelectedVoicePreset() {
        generationSettings.voicePath = ""
        saveCurrentProject()
    }

    public func deleteVoicePreset(_ presetID: UUID) throws {
        let deletedPreset = voicePresets.first { $0.id == presetID }
        try voicePresetStore.deletePreset(presetID)
        refreshVoicePresets()

        if let deletedPreset, generationSettings.voicePath == deletedPreset.audioPath {
            generationSettings.voicePath = ""
            saveCurrentProject()
        }
    }

    public func openProject(_ projectID: UUID) throws {
        guard let project = try projectLibraryStore.loadProject(projectID) else { return }
        cancelActiveGenerationIfNeeded()
        applySnapshot(project.snapshot, restoringInFlightPhase: true)
        currentProjectID = project.id
        selectedStep = project.snapshot.hasGeneratedOutput ? .generate : .edit
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationID = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = false
        saveCurrentProject()
    }

    public func deleteProject(_ projectID: UUID) throws {
        _ = try projectLibraryStore.deleteProject(projectID)
        try removeProjectFiles(projectID: projectID)
        refreshSavedProjects()

        if projectID == currentProjectID {
            startNewProject()
        }
    }

    public func splitSourceText() {
        phase = .splitting
        errorMessage = nil

        do {
            segments = try TextSplitter.split(
                sourceText,
                minCharacters: splitSettings.minCharacters,
                maxCharacters: splitSettings.maxCharacters
            )
            resetGenerationResult()
            selectedStep = .edit
            phase = .idle
            saveCurrentProject()
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
        }
    }

    public func addSegment(after segmentID: Segment.ID?) {
        let newSegment = Segment(text: "")
        if let segmentID, let index = segments.firstIndex(where: { $0.id == segmentID }) {
            segments.insert(newSegment, at: segments.index(after: index))
        } else {
            segments.append(newSegment)
        }
        resetGenerationResult()
        saveCurrentProject()
    }

    public func deleteSegments(at offsets: IndexSet) {
        segments.remove(atOffsets: offsets)
        resetGenerationResult()
        saveCurrentProject()
    }

    public func updateSegment(_ segmentID: Segment.ID, text: String) {
        guard let index = segments.firstIndex(where: { $0.id == segmentID }) else { return }
        segments[index].text = text
        resetGenerationResult()
        saveCurrentProject()
    }

    public func startGeneration() {
        errorMessage = nil
        finalOutputPath = nil
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        let generationSegments = segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        guard !generationSegments.isEmpty else {
            failValidation("Add at least one non-empty segment before generating.")
            return
        }

        guard !generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            failValidation("Choose a voice audio file before generating.")
            return
        }

        completedSegments = 0
        totalSegments = generationSegments.count
        currentSegmentPreview = generationSegments.first?.text ?? ""
        currentSegmentIndex = 1
        generatedAudios = generationSegments.enumerated().map { index, segment in
            GeneratedAudio(
                segmentID: segment.id,
                ordinal: index + 1,
                text: segment.text,
                isSelected: true,
                status: index == 0 ? .running : .pending
            )
        }
        logs = ["正在启动语音生成模型，启动时间由本机配置决定。"]
        activeGenerationSegments = generationSegments
        let generationID = UUID()
        activeGenerationID = generationID
        generationStartedAt = Date()
        isIgnoringGenerationEvents = false
        phase = .generatingSegments
        selectedStep = .generate
        saveCurrentProject()

        do {
            try runner.start(
                segments: generationSegments,
                splitSettings: splitSettings,
                generationSettings: generationSettings,
                backendSettings: backendSettings,
                workDirectory: segmentGenerationDirectory(generationID: generationID)
            ) { [weak self] event in
                self?.apply(event, generationID: generationID)
            }
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
            activeRegenerationAudioID = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            currentSegmentIndex = nil
            generationStartedAt = nil
            saveCurrentProject()
        }
    }

    public func cancelGeneration() {
        runner.cancel()
        phase = .cancelled
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationID = nil
        generationStartedAt = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = true
        saveCurrentProject()
    }

    public var generationSegmentProgresses: [GenerationSegmentProgress] {
        let progressSegments = activeGenerationSegments ?? segments.filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        return progressSegments.enumerated().map { index, segment in
            let ordinal = index + 1
            let status = segmentStatus(for: ordinal)
            return GenerationSegmentProgress(
                id: segment.id,
                ordinal: ordinal,
                text: segment.text,
                status: status,
                progress: progressValue(for: status)
            )
        }
    }

    public func apply(_ event: JobEvent) {
        apply(event, generationID: nil)
    }

    public func setGeneratedAudioSelection(_ audioID: GeneratedAudio.ID, isSelected: Bool) {
        guard let index = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return }
        generatedAudios[index].isSelected = isSelected
        saveCurrentProject()
    }

    public func setAllGeneratedAudioSelection(_ isSelected: Bool) {
        for index in generatedAudios.indices where canSelectGeneratedAudio(generatedAudios[index]) {
            generatedAudios[index].isSelected = isSelected
        }
        saveCurrentProject()
    }

    public func updateGeneratedAudioText(_ audioID: GeneratedAudio.ID, text: String) {
        guard let audioIndex = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return }
        guard phase != .generatingSegments && phase != .concatenating else { return }

        let segmentID = generatedAudios[audioIndex].segmentID
        let oldText = generatedAudios[audioIndex].text
        generatedAudios[audioIndex].text = text

        if let segmentIndex = segments.firstIndex(where: { $0.id == segmentID }) {
            segments[segmentIndex].text = text
        }

        if text != oldText {
            generatedAudios[audioIndex].status = .pending
            generatedAudios[audioIndex].errorMessage = nil
            clearWaveformCache(at: audioIndex)
            finalOutputPath = nil
            if phase == .completed {
                phase = .awaitingConcat
            }
        }

        saveCurrentProject()
    }

    @discardableResult
    public func commitInsertedGeneratedAudio(after audioID: GeneratedAudio.ID, text: String) -> GeneratedAudio.ID? {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return nil }
        guard phase != .generatingSegments && phase != .concatenating else { return nil }
        guard let audioIndex = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return nil }

        let currentAudio = generatedAudios[audioIndex]
        let newSegment = Segment(text: trimmedText)
        if let segmentIndex = segments.firstIndex(where: { $0.id == currentAudio.segmentID }) {
            segments.insert(newSegment, at: segments.index(after: segmentIndex))
        } else {
            segments.append(newSegment)
        }

        generatedAudios.insert(
            GeneratedAudio(
                segmentID: newSegment.id,
                ordinal: audioIndex + 2,
                text: trimmedText,
                audioPath: nil,
                isSelected: true,
                status: .pending
            ),
            at: generatedAudios.index(after: audioIndex)
        )
        renumberGeneratedAudios()
        resetProgressForGeneratedAudios()
        finalOutputPath = nil
        if phase == .completed {
            phase = .awaitingConcat
        }
        saveCurrentProject()
        return generatedAudios[audioIndex + 1].id
    }

    public func deleteGeneratedAudio(_ audioID: GeneratedAudio.ID) throws {
        guard let index = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return }
        let audio = generatedAudios.remove(at: index)
        segments.removeAll { $0.id == audio.segmentID }
        if let audioPath = audio.audioPath {
            try? FileManager.default.removeItem(atPath: audioPath)
        }
        renumberGeneratedAudios()
        resetProgressForGeneratedAudios()
        saveCurrentProject()
    }

    public func startConcatenation() {
        let selectedAudioPaths = generatedAudios
            .filter { $0.isSelected && $0.status == .completed }
            .compactMap(\.audioPath)

        guard !selectedAudioPaths.isEmpty else {
            failValidation("至少选择一条已生成音频后再合成。")
            saveCurrentProject()
            return
        }

        errorMessage = nil
        phase = .concatenating
        currentSegmentIndex = nil
        appendLog("开始合并 \(selectedAudioPaths.count) 条音频")
        saveCurrentProject()

        let outputURL = projectAudioDirectory().appendingPathComponent("combined.wav")
        let generationID = UUID()
        activeGenerationID = generationID
        generationStartedAt = Date()
        isIgnoringGenerationEvents = false

        do {
            try runner.startConcatenation(
                audioPaths: selectedAudioPaths,
                splitSettings: splitSettings,
                outputURL: outputURL,
                backendSettings: backendSettings,
                workDirectory: projectAudioDirectory()
            ) { [weak self] event in
                self?.apply(event, generationID: generationID)
            }
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationID = nil
            generationStartedAt = nil
            saveCurrentProject()
        }
    }

    public func regenerateGeneratedAudio(_ audioID: GeneratedAudio.ID, replacementText: String? = nil) {
        guard generatedAudios.contains(where: { $0.id == audioID }) else { return }
        guard phase != .generatingSegments && phase != .concatenating else { return }
        if let replacementText {
            guard !replacementText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            updateGeneratedAudioText(audioID, text: replacementText)
        }
        guard let refreshedAudioIndex = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return }
        guard let segment = segments.first(where: { $0.id == generatedAudios[refreshedAudioIndex].segmentID }) else { return }
        guard !segment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard !generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        errorMessage = nil
        activeRegenerationAudioID = audioID
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationSegments = [segment]
        let generationID = UUID()
        activeGenerationID = generationID
        generationStartedAt = Date()
        isIgnoringGenerationEvents = false
        completedSegments = 0
        totalSegments = 1
        currentSegmentIndex = 1
        currentSegmentPreview = segment.text
        phase = .generatingSegments
        if let audioPath = generatedAudios[refreshedAudioIndex].audioPath {
            try? FileManager.default.removeItem(atPath: audioPath)
        }
        generatedAudios[refreshedAudioIndex].audioPath = nil
        generatedAudios[refreshedAudioIndex].status = .running
        generatedAudios[refreshedAudioIndex].errorMessage = nil
        clearWaveformCache(at: refreshedAudioIndex)
        finalOutputPath = nil
        saveCurrentProject()

        do {
            try runner.start(
                segments: [segment],
                splitSettings: splitSettings,
                generationSettings: generationSettings,
                backendSettings: backendSettings,
                workDirectory: segmentGenerationDirectory(generationID: generationID)
            ) { [weak self] event in
                self?.apply(event, generationID: generationID)
            }
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            if let failedAudioIndex = generatedAudios.firstIndex(where: { $0.id == audioID }) {
                generatedAudios[failedAudioIndex].status = .failed
                generatedAudios[failedAudioIndex].errorMessage = error.localizedDescription
            }
            activeRegenerationAudioID = nil
            activeGenerationSegments = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            generationStartedAt = nil
            saveCurrentProject()
        }
    }

    @discardableResult
    public func regenerateSelectedGeneratedAudios(
        request: GeneratedAudioRegenerationRequest = .init()
    ) -> Bool {
        guard phase != .generatingSegments && phase != .concatenating else { return false }

        guard !generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            failValidation("Choose a voice audio file before generating.")
            saveCurrentProject()
            return false
        }

        applySelectedRegenerationRequest(request)

        let selectedPairs = generatedAudios.compactMap { audio -> (audio: GeneratedAudio, segment: Segment)? in
            guard audio.isSelected,
                  let segment = segments.first(where: { $0.id == audio.segmentID }),
                  !segment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return (audio, segment)
        }

        guard !selectedPairs.isEmpty else {
            failValidation("至少选择一条可生成的音频后再重新生成。")
            saveCurrentProject()
            return false
        }

        errorMessage = nil
        finalOutputPath = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = selectedPairs.map(\.audio.id)
        activeGenerationSegments = selectedPairs.map(\.segment)
        let generationID = UUID()
        activeGenerationID = generationID
        generationStartedAt = Date()
        isIgnoringGenerationEvents = false
        completedSegments = 0
        totalSegments = selectedPairs.count
        currentSegmentIndex = 1
        currentSegmentPreview = selectedPairs[0].segment.text
        phase = .generatingSegments
        selectedStep = .generate
        logs = ["正在启动语音生成模型，启动时间由本机配置决定。"]

        for (offset, pair) in selectedPairs.enumerated() {
            guard let index = generatedAudios.firstIndex(where: { $0.id == pair.audio.id }) else { continue }
            if let audioPath = generatedAudios[index].audioPath {
                try? FileManager.default.removeItem(atPath: audioPath)
            }
            generatedAudios[index].audioPath = nil
            generatedAudios[index].status = offset == 0 ? .running : .pending
            generatedAudios[index].errorMessage = nil
            clearWaveformCache(at: index)
        }
        saveCurrentProject()

        do {
            try runner.start(
                segments: selectedPairs.map(\.segment),
                splitSettings: splitSettings,
                generationSettings: generationSettings,
                backendSettings: backendSettings,
                workDirectory: segmentGenerationDirectory(generationID: generationID)
            ) { [weak self] event in
                self?.apply(event, generationID: generationID)
            }
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            saveCurrentProject()
        }

        return true
    }

    private func applySelectedRegenerationRequest(_ request: GeneratedAudioRegenerationRequest) {
        for (audioID, text) in request.textOverrides {
            guard let audioIndex = generatedAudios.firstIndex(where: { $0.id == audioID }),
                  generatedAudios[audioIndex].isSelected else { continue }
            let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedText.isEmpty else { continue }

            generatedAudios[audioIndex].text = trimmedText
            let segmentID = generatedAudios[audioIndex].segmentID
            if let segmentIndex = segments.firstIndex(where: { $0.id == segmentID }) {
                segments[segmentIndex].text = trimmedText
            }
        }

        var insertionAnchorByOriginalAudioID: [GeneratedAudio.ID: GeneratedAudio.ID] = [:]
        for draft in request.insertedDrafts {
            let trimmedText = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard draft.isSelected, !trimmedText.isEmpty else { continue }

            let insertionAnchor = insertionAnchorByOriginalAudioID[draft.afterAudioID] ?? draft.afterAudioID
            guard let audioIndex = generatedAudios.firstIndex(where: { $0.id == insertionAnchor }) else { continue }

            let currentAudio = generatedAudios[audioIndex]
            let newSegment = Segment(text: trimmedText)
            if let segmentIndex = segments.firstIndex(where: { $0.id == currentAudio.segmentID }) {
                segments.insert(newSegment, at: segments.index(after: segmentIndex))
            } else {
                segments.append(newSegment)
            }

            let newAudio = GeneratedAudio(
                segmentID: newSegment.id,
                ordinal: audioIndex + 2,
                text: trimmedText,
                audioPath: nil,
                isSelected: true,
                status: .pending
            )
            generatedAudios.insert(newAudio, at: generatedAudios.index(after: audioIndex))
            insertionAnchorByOriginalAudioID[draft.afterAudioID] = newAudio.id
        }
        renumberGeneratedAudios()
    }

    public func exportGeneratedAudio(_ audioID: GeneratedAudio.ID, to destinationURL: URL) throws {
        guard let audio = generatedAudios.first(where: { $0.id == audioID }),
              audio.status == .completed,
              let audioPath = audio.audioPath else { return }
        try copyAudioFile(from: URL(fileURLWithPath: audioPath), to: destinationURL)
    }

    public func exportSelectedGeneratedAudios(to directoryURL: URL, includeAll: Bool = false) throws {
        let audios = generatedAudios.filter { audio in
            (includeAll || audio.isSelected) && audio.status == .completed && audio.audioPath != nil
        }

        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        for audio in audios {
            guard let audioPath = audio.audioPath else { continue }
            let fileName = String(format: "%02d-%@", audio.ordinal, URL(fileURLWithPath: audioPath).lastPathComponent)
            try copyAudioFile(
                from: URL(fileURLWithPath: audioPath),
                to: directoryURL.appendingPathComponent(fileName)
            )
        }
    }

    public func refreshGeneratedAudioWaveform(_ audioID: GeneratedAudio.ID, targetSampleCount: Int = 60) throws {
        guard let index = generatedAudios.firstIndex(where: { $0.id == audioID }) else { return }
        guard generatedAudios[index].status == .completed,
              let audioPath = generatedAudios[index].audioPath else { return }

        let audioURL = URL(fileURLWithPath: audioPath)
        let modifiedAt = try audioFileModifiedAt(audioURL)
        if generatedAudios[index].waveformSourceModifiedAt == modifiedAt,
           !generatedAudios[index].waveformPeaks.isEmpty {
            return
        }

        generatedAudios[index].waveformPeaks = try AudioWaveformAnalyzer().peaks(
            for: audioURL,
            targetSampleCount: targetSampleCount
        )
        generatedAudios[index].waveformSourceModifiedAt = modifiedAt
        saveCurrentProject()
    }

    public func exportFinalAudio(to destinationURL: URL) throws {
        guard let finalOutputPath else { return }
        try copyAudioFile(from: URL(fileURLWithPath: finalOutputPath), to: destinationURL)
    }

    private func apply(_ event: JobEvent, generationID: UUID?) {
        if let generationID, generationID != activeGenerationID {
            return
        }

        guard !isIgnoringGenerationEvents else { return }

        switch event.type {
        case "job_started":
            phase = .generatingSegments
            completedSegments = 0
            let previewSegments = activeGenerationSegments ?? segments
            totalSegments = event.total ?? previewSegments.count
            currentSegmentPreview = previewSegments.first?.text ?? ""
            currentSegmentIndex = previewSegments.isEmpty ? nil : 1
            if generationStartedAt == nil {
                generationStartedAt = Date()
            }
            appendLog("开始生成：\(totalSegments) 段")
        case "segment_started":
            phase = .generatingSegments
            if let total = event.total {
                totalSegments = total
            }
            currentSegmentIndex = event.index
            currentSegmentPreview = segmentPreview(for: event.index)
            markGeneratedAudioRunning(eventIndex: event.index)
            appendLog("开始第 \(event.index ?? completedSegments + 1) / \(max(totalSegments, event.total ?? 0)) 段")
        case "segment_completed":
            if let total = event.total {
                totalSegments = total
            }
            completedSegments = completedCount(from: event)
            currentSegmentIndex = completedSegments >= totalSegments ? nil : event.index
            currentSegmentPreview = segmentPreview(for: event.index)
            markGeneratedAudioCompleted(eventIndex: event.index, audioPath: event.audio)
            appendLog("完成第 \(completedSegments) / \(max(totalSegments, completedSegments)) 段")
            saveCurrentProject()
        case "segments_completed":
            phase = .awaitingConcat
            activeGenerationSegments = nil
            activeRegenerationAudioID = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            resetProgressForGeneratedAudios()
            appendLog("分段音频生成完成，等待合成")
            saveCurrentProject()
        case "concat_started":
            phase = .concatenating
            currentSegmentIndex = nil
            appendLog("开始合并音频")
            saveCurrentProject()
        case "job_completed":
            phase = .completed
            finalOutputPath = event.output
            appendLog("生成完成，总用时 \(formattedGenerationDuration())")
            activeGenerationSegments = nil
            activeRegenerationAudioID = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            saveCurrentProject()
        case "job_failed":
            phase = .failed
            errorMessage = event.message
            appendLog("生成失败：\(event.message ?? "未知错误")")
            activeGenerationSegments = nil
            markActiveGeneratedAudioFailed(event.message)
            activeRegenerationAudioID = nil
            activeSelectedRegenerationAudioIDs = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            saveCurrentProject()
        case "log":
            break
        default:
            break
        }
    }

    @discardableResult
    public func saveCurrentProject() -> Bool {
        let snapshot = makeSnapshot()

        do {
            if snapshot.hasProjectContent {
                try projectLibraryStore.upsert(projectID: currentProjectID, snapshot: snapshot)
            }
            refreshSavedProjects()
            return true
        } catch {
            appendLog("Failed to save project: \(error.localizedDescription)")
            return false
        }
    }

    private func makeSnapshot() -> ProjectSnapshot {
        ProjectSnapshot(
            sourceText: sourceText,
            segments: segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            selectedStep: selectedStep,
            phase: phase,
            completedSegments: completedSegments,
            totalSegments: totalSegments,
            currentSegmentPreview: currentSegmentPreview,
            generatedAudios: generatedAudios,
            finalOutputPath: finalOutputPath,
            errorMessage: errorMessage,
            logs: logs
        )
    }

    private func applySnapshot(_ snapshot: ProjectSnapshot, restoringInFlightPhase: Bool) {
        sourceText = snapshot.sourceText
        segments = snapshot.segments
        splitSettings = snapshot.splitSettings
        generationSettings = snapshot.generationSettings
        selectedStep = snapshot.selectedStep
        phase = restoringInFlightPhase ? normalizedRestoredPhase(snapshot.phase) : snapshot.phase
        completedSegments = snapshot.completedSegments
        totalSegments = snapshot.totalSegments
        currentSegmentPreview = snapshot.currentSegmentPreview
        generatedAudios = snapshot.generatedAudios
        audioReviewDraftState = AudioReviewDraftState()
        finalOutputPath = snapshot.finalOutputPath
        errorMessage = snapshot.errorMessage
        logs = snapshot.logs
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationID = nil
        generationStartedAt = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = false
    }

    private func failValidation(_ message: String) {
        phase = .failed
        errorMessage = message
    }

    private func resetGenerationResult() {
        phase = .idle
        completedSegments = 0
        totalSegments = 0
        currentSegmentPreview = ""
        generatedAudios = []
        audioReviewDraftState = AudioReviewDraftState()
        finalOutputPath = nil
        errorMessage = nil
        logs = []
        activeGenerationSegments = nil
        activeRegenerationAudioID = nil
        activeSelectedRegenerationAudioIDs = nil
        activeGenerationID = nil
        generationStartedAt = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = false
    }

    private func cancelActiveGenerationIfNeeded() {
        guard phase == .generatingSegments || phase == .concatenating else { return }
        runner.cancel()
        isIgnoringGenerationEvents = true
    }

    private func segmentStatus(for ordinal: Int) -> GenerationSegmentProgress.Status {
        if phase == .completed || phase == .awaitingConcat || phase == .concatenating || ordinal <= completedSegments {
            return .completed
        }

        if phase == .generatingSegments && currentSegmentIndex == ordinal {
            return .running
        }

        return .pending
    }

    private func progressValue(for status: GenerationSegmentProgress.Status) -> Double? {
        switch status {
        case .pending:
            return 0
        case .running:
            return nil
        case .completed:
            return 1
        }
    }

    private func completedCount(from event: JobEvent) -> Int {
        guard let index = event.index else {
            return min(completedSegments + 1, max(totalSegments, completedSegments + 1))
        }

        return min(max(index, 0), max(totalSegments, index))
    }

    private func segmentPreview(for eventIndex: Int?) -> String {
        guard let eventIndex else { return currentSegmentPreview }

        let oneBasedIndex = eventIndex - 1
        let previewSegments = activeGenerationSegments ?? segments
        if previewSegments.indices.contains(oneBasedIndex) {
            return previewSegments[oneBasedIndex].text
        }

        return currentSegmentPreview
    }

    private func appendLog(_ message: String?) {
        guard let message, !message.isEmpty else { return }
        logs.append(message)
        if logs.count > 500 {
            logs.removeFirst(logs.count - 500)
        }
    }

    private func markGeneratedAudioRunning(eventIndex: Int?) {
        guard let index = generatedAudioIndex(for: eventIndex) else { return }
        generatedAudios[index].status = .running
        generatedAudios[index].errorMessage = nil
    }

    private func markGeneratedAudioCompleted(eventIndex: Int?, audioPath: String?) {
        guard let index = generatedAudioIndex(for: eventIndex) else { return }
        generatedAudios[index].status = .completed
        generatedAudios[index].audioPath = audioPath
        generatedAudios[index].errorMessage = nil
        clearWaveformCache(at: index)
        if activeRegenerationAudioID == nil,
           let eventIndex,
           let nextIndex = generatedAudioIndex(for: eventIndex + 1) {
            generatedAudios[nextIndex].status = .running
        }
    }

    private func markActiveGeneratedAudioFailed(_ message: String?) {
        if let activeRegenerationAudioID,
           let index = generatedAudios.firstIndex(where: { $0.id == activeRegenerationAudioID }) {
            generatedAudios[index].status = .failed
            generatedAudios[index].errorMessage = message
            return
        }

        guard let currentSegmentIndex,
              let index = generatedAudioIndex(for: currentSegmentIndex) else { return }
        generatedAudios[index].status = .failed
        generatedAudios[index].errorMessage = message
    }

    private func generatedAudioIndex(for eventIndex: Int?) -> Int? {
        if let activeRegenerationAudioID {
            return generatedAudios.firstIndex { $0.id == activeRegenerationAudioID }
        }

        guard let eventIndex else { return nil }
        let zeroBasedIndex = eventIndex - 1
        if let activeSelectedRegenerationAudioIDs {
            guard activeSelectedRegenerationAudioIDs.indices.contains(zeroBasedIndex) else { return nil }
            let audioID = activeSelectedRegenerationAudioIDs[zeroBasedIndex]
            return generatedAudios.firstIndex { $0.id == audioID }
        }
        guard generatedAudios.indices.contains(zeroBasedIndex) else { return nil }
        return zeroBasedIndex
    }

    private func renumberGeneratedAudios() {
        for index in generatedAudios.indices {
            generatedAudios[index].ordinal = index + 1
        }
    }

    private func resetProgressForGeneratedAudios() {
        completedSegments = generatedAudios.filter { $0.status == .completed }.count
        totalSegments = generatedAudios.count
        currentSegmentPreview = ""
        currentSegmentIndex = nil
    }

    private func clearWaveformCache(at index: Int) {
        guard generatedAudios.indices.contains(index) else { return }
        generatedAudios[index].waveformPeaks = []
        generatedAudios[index].waveformSourceModifiedAt = nil
    }

    private func audioFileModifiedAt(_ audioURL: URL) throws -> Date {
        let attributes = try FileManager.default.attributesOfItem(atPath: audioURL.path)
        guard let modifiedAt = attributes[.modificationDate] as? Date else {
            return Date.distantPast
        }
        return Date(timeIntervalSince1970: floor(modifiedAt.timeIntervalSince1970))
    }

    private func defaultGenerationSettings() -> GenerationSettings {
        GenerationSettings()
    }

    private func saveBackendSettings() {
        do {
            try backendSettingsStore.save(backendSettings)
        } catch {
            appendLog("Failed to save backend settings: \(error.localizedDescription)")
        }
    }

    private func projectDirectory() -> URL {
        AppPaths.projectDirectory(projectID: currentProjectID, root: projectStorageDirectory)
    }

    private func projectAudioDirectory() -> URL {
        AppPaths.projectAudioDirectory(projectID: currentProjectID, root: projectStorageDirectory)
    }

    private func segmentGenerationDirectory(generationID: UUID) -> URL {
        projectAudioDirectory()
            .appendingPathComponent("generation-\(generationID.uuidString)", isDirectory: true)
    }

    private func removeProjectFiles(projectID: UUID) throws {
        let directory = AppPaths.projectDirectory(projectID: projectID, root: projectStorageDirectory)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    private func copyAudioFile(from sourceURL: URL, to destinationURL: URL) throws {
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
    }

    private func canSelectGeneratedAudio(_ audio: GeneratedAudio) -> Bool {
        audio.status == .completed && audio.audioPath != nil
    }

    private func formattedGenerationDuration() -> String {
        guard let generationStartedAt else { return "0.0 秒" }
        let duration = max(0, Date().timeIntervalSince(generationStartedAt))
        if duration < 60 {
            return String(format: "%.1f 秒", duration)
        }

        let totalSeconds = Int(duration.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes < 60 {
            return "\(minutes) 分 \(seconds) 秒"
        }

        let hours = minutes / 60
        return "\(hours) 小时 \(minutes % 60) 分 \(seconds) 秒"
    }

    private func normalizedRestoredPhase(_ phase: GenerationPhase) -> GenerationPhase {
        switch phase {
        case .splitting, .generatingSegments, .concatenating:
            return .idle
        case .idle, .awaitingConcat, .completed, .failed, .cancelled:
            return phase
        }
    }
}

private extension ProjectSnapshot {
    var hasProjectContent: Bool {
        if !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        || !generatedAudios.isEmpty
        || finalOutputPath != nil
    }

    var hasGeneratedOutput: Bool {
        !generatedAudios.isEmpty || finalOutputPath != nil
    }
}
