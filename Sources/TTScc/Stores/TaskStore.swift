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
    public var logs: [String]
    public var finalOutputPath: String?
    public var errorMessage: String?
    public private(set) var currentSegmentIndex: Int?
    public private(set) var currentProjectID: UUID
    public private(set) var savedProjects: [SavedProject]
    public private(set) var voicePresets: [VoicePreset]

    @ObservationIgnored private let runner: any PythonJobRunning
    @ObservationIgnored private let recentTaskStore: RecentTaskStore
    @ObservationIgnored private let projectLibraryStore: ProjectLibraryStore
    @ObservationIgnored private let voicePresetStore: VoicePresetStore
    @ObservationIgnored private var activeGenerationSegments: [Segment]?
    @ObservationIgnored private var activeGenerationID: UUID?
    @ObservationIgnored private var generationStartedAt: Date?
    @ObservationIgnored private var isIgnoringGenerationEvents = false

    public init(
        runner: any PythonJobRunning = PythonJobRunner(),
        recentTaskStore: RecentTaskStore = RecentTaskStore(),
        projectLibraryStore: ProjectLibraryStore = ProjectLibraryStore(),
        voicePresetStore: VoicePresetStore = VoicePresetStore()
    ) {
        self.sourceText = ""
        self.segments = []
        self.splitSettings = SplitSettings()
        self.generationSettings = GenerationSettings()
        self.selectedStep = .import
        self.phase = .idle
        self.completedSegments = 0
        self.totalSegments = 0
        self.currentSegmentPreview = ""
        self.logs = []
        self.finalOutputPath = nil
        self.errorMessage = nil
        self.currentSegmentIndex = nil
        self.currentProjectID = UUID()
        self.savedProjects = []
        self.voicePresets = []
        self.runner = runner
        self.recentTaskStore = recentTaskStore
        self.projectLibraryStore = projectLibraryStore
        self.voicePresetStore = voicePresetStore
        refreshSavedProjects()
        refreshVoicePresets()
    }

    public func startNewProject() {
        cancelActiveGenerationIfNeeded()
        sourceText = ""
        segments = []
        splitSettings = SplitSettings()
        generationSettings = GenerationSettings()
        selectedStep = .import
        phase = .idle
        completedSegments = 0
        totalSegments = 0
        currentSegmentPreview = ""
        logs = []
        finalOutputPath = nil
        errorMessage = nil
        currentSegmentIndex = nil
        currentProjectID = UUID()
        activeGenerationSegments = nil
        activeGenerationID = nil
        generationStartedAt = nil
        isIgnoringGenerationEvents = false
        saveRecentTask()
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
            saveRecentTask()
        }

        return preset
    }

    public func applyVoicePreset(_ presetID: UUID) {
        guard let preset = voicePresets.first(where: { $0.id == presetID }) else { return }
        generationSettings.voicePath = preset.audioPath
        saveRecentTask()
    }

    public func deleteVoicePreset(_ presetID: UUID) throws {
        let deletedPreset = voicePresets.first { $0.id == presetID }
        try voicePresetStore.deletePreset(presetID)
        refreshVoicePresets()

        if let deletedPreset, generationSettings.voicePath == deletedPreset.audioPath {
            generationSettings.voicePath = ""
            saveRecentTask()
        }
    }

    public func openProject(_ projectID: UUID) throws {
        guard let project = try projectLibraryStore.loadProject(projectID) else { return }
        cancelActiveGenerationIfNeeded()
        applySnapshot(project.snapshot, restoringInFlightPhase: true)
        currentProjectID = project.id
        selectedStep = .edit
        activeGenerationSegments = nil
        activeGenerationID = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = false
        saveRecentTask()
    }

    public func deleteProject(_ projectID: UUID) throws {
        try projectLibraryStore.deleteProject(projectID)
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
            saveRecentTask()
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
        saveRecentTask()
    }

    public func deleteSegments(at offsets: IndexSet) {
        segments.remove(atOffsets: offsets)
        resetGenerationResult()
        saveRecentTask()
    }

    public func updateSegment(_ segmentID: Segment.ID, text: String) {
        guard let index = segments.firstIndex(where: { $0.id == segmentID }) else { return }
        segments[index].text = text
        resetGenerationResult()
        saveRecentTask()
    }

    public func startGeneration() {
        errorMessage = nil
        finalOutputPath = nil
        activeGenerationSegments = nil
        let generationSegments = segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        guard !generationSegments.isEmpty else {
            failValidation("Add at least one non-empty segment before generating.")
            return
        }

        guard !generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            failValidation("Choose a voice audio file before generating.")
            return
        }

        guard !generationSettings.outputPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            failValidation("Choose an output path before generating.")
            return
        }

        completedSegments = 0
        totalSegments = generationSegments.count
        currentSegmentPreview = generationSegments.first?.text ?? ""
        currentSegmentIndex = 1
        logs = ["正在启动语音生成模型，启动时间由本机配置决定。"]
        activeGenerationSegments = generationSegments
        let generationID = UUID()
        activeGenerationID = generationID
        generationStartedAt = Date()
        isIgnoringGenerationEvents = false
        phase = .generatingSegments
        selectedStep = .generate
        saveRecentTask()

        do {
            try runner.start(
                segments: generationSegments,
                splitSettings: splitSettings,
                generationSettings: generationSettings,
                workDirectory: nil
            ) { [weak self] event in
                self?.apply(event, generationID: generationID)
            }
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
            activeGenerationID = nil
            currentSegmentIndex = nil
            generationStartedAt = nil
            saveRecentTask()
        }
    }

    public func cancelGeneration() {
        runner.cancel()
        phase = .cancelled
        activeGenerationSegments = nil
        activeGenerationID = nil
        generationStartedAt = nil
        currentSegmentIndex = nil
        isIgnoringGenerationEvents = true
        saveRecentTask()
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
            appendLog("开始第 \(event.index ?? completedSegments + 1) / \(max(totalSegments, event.total ?? 0)) 段")
        case "segment_completed":
            if let total = event.total {
                totalSegments = total
            }
            completedSegments = completedCount(from: event)
            currentSegmentIndex = completedSegments >= totalSegments ? nil : event.index
            currentSegmentPreview = segmentPreview(for: event.index)
            appendLog("完成第 \(completedSegments) / \(max(totalSegments, completedSegments)) 段")
            saveRecentTask()
        case "concat_started":
            phase = .concatenating
            currentSegmentIndex = nil
            appendLog("开始合并音频")
            saveRecentTask()
        case "job_completed":
            phase = .completed
            finalOutputPath = event.output
            appendLog("生成完成，总用时 \(formattedGenerationDuration())")
            activeGenerationSegments = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            saveRecentTask()
        case "job_failed":
            phase = .failed
            errorMessage = event.message
            appendLog("生成失败：\(event.message ?? "未知错误")")
            activeGenerationSegments = nil
            activeGenerationID = nil
            generationStartedAt = nil
            currentSegmentIndex = nil
            saveRecentTask()
        case "log":
            break
        default:
            break
        }
    }

    public func saveRecentTask() {
        let snapshot = makeSnapshot()

        do {
            try recentTaskStore.save(snapshot)
            if snapshot.hasProjectContent {
                try projectLibraryStore.upsert(projectID: currentProjectID, snapshot: snapshot)
            }
            refreshSavedProjects()
        } catch {
            appendLog("Failed to save recent task: \(error.localizedDescription)")
        }
    }

    private func makeSnapshot() -> RecentTaskSnapshot {
        RecentTaskSnapshot(
            sourceText: sourceText,
            segments: segments,
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            selectedStep: selectedStep,
            phase: phase,
            completedSegments: completedSegments,
            totalSegments: totalSegments,
            currentSegmentPreview: currentSegmentPreview,
            finalOutputPath: finalOutputPath,
            errorMessage: errorMessage,
            logs: logs
        )
    }

    public func restoreRecentTask() {
        do {
            guard let snapshot = try recentTaskStore.load() else { return }
            applySnapshot(snapshot, restoringInFlightPhase: true)
            refreshSavedProjects()
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
            activeGenerationID = nil
            isIgnoringGenerationEvents = false
        }
    }

    private func applySnapshot(_ snapshot: RecentTaskSnapshot, restoringInFlightPhase: Bool) {
        sourceText = snapshot.sourceText
        segments = snapshot.segments
        splitSettings = snapshot.splitSettings
        generationSettings = snapshot.generationSettings
        selectedStep = snapshot.selectedStep
        phase = restoringInFlightPhase ? normalizedRestoredPhase(snapshot.phase) : snapshot.phase
        completedSegments = snapshot.completedSegments
        totalSegments = snapshot.totalSegments
        currentSegmentPreview = snapshot.currentSegmentPreview
        finalOutputPath = snapshot.finalOutputPath
        errorMessage = snapshot.errorMessage
        logs = snapshot.logs
        activeGenerationSegments = nil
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
        finalOutputPath = nil
        errorMessage = nil
        logs = []
        activeGenerationSegments = nil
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
        if phase == .completed || phase == .concatenating || ordinal <= completedSegments {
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
        case .idle, .completed, .failed, .cancelled:
            return phase
        }
    }
}

private extension RecentTaskSnapshot {
    var hasProjectContent: Bool {
        if !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return segments.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}
