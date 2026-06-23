import Observation
import Foundation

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

    @ObservationIgnored private let runner: any PythonJobRunning
    @ObservationIgnored private let recentTaskStore: RecentTaskStore
    @ObservationIgnored private var activeGenerationSegments: [Segment]?
    @ObservationIgnored private var activeGenerationID: UUID?
    @ObservationIgnored private var isIgnoringGenerationEvents = false

    public init(
        runner: any PythonJobRunning = PythonJobRunner(),
        recentTaskStore: RecentTaskStore = RecentTaskStore()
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
        self.runner = runner
        self.recentTaskStore = recentTaskStore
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
        activeGenerationSegments = generationSegments
        let generationID = UUID()
        activeGenerationID = generationID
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
            saveRecentTask()
        }
    }

    public func cancelGeneration() {
        runner.cancel()
        phase = .cancelled
        activeGenerationSegments = nil
        activeGenerationID = nil
        isIgnoringGenerationEvents = true
        saveRecentTask()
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
        case "segment_completed":
            if let total = event.total {
                totalSegments = total
            }
            completedSegments = completedCount(from: event)
            currentSegmentPreview = segmentPreview(for: event.index)
            saveRecentTask()
        case "concat_started":
            phase = .concatenating
            saveRecentTask()
        case "job_completed":
            phase = .completed
            finalOutputPath = event.output
            activeGenerationSegments = nil
            activeGenerationID = nil
            saveRecentTask()
        case "job_failed":
            phase = .failed
            errorMessage = event.message
            activeGenerationSegments = nil
            activeGenerationID = nil
            saveRecentTask()
        case "log":
            appendLog(event.message)
        default:
            break
        }
    }

    public func saveRecentTask() {
        let snapshot = RecentTaskSnapshot(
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

        do {
            try recentTaskStore.save(snapshot)
        } catch {
            appendLog("Failed to save recent task: \(error.localizedDescription)")
        }
    }

    public func restoreRecentTask() {
        do {
            guard let snapshot = try recentTaskStore.load() else { return }
            sourceText = snapshot.sourceText
            segments = snapshot.segments
            splitSettings = snapshot.splitSettings
            generationSettings = snapshot.generationSettings
            selectedStep = snapshot.selectedStep
            phase = normalizedRestoredPhase(snapshot.phase)
            completedSegments = snapshot.completedSegments
            totalSegments = snapshot.totalSegments
            currentSegmentPreview = snapshot.currentSegmentPreview
            finalOutputPath = snapshot.finalOutputPath
            errorMessage = snapshot.errorMessage
            logs = snapshot.logs
            activeGenerationSegments = nil
            activeGenerationID = nil
            isIgnoringGenerationEvents = false
        } catch {
            phase = .failed
            errorMessage = error.localizedDescription
            activeGenerationSegments = nil
            activeGenerationID = nil
            isIgnoringGenerationEvents = false
        }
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
        isIgnoringGenerationEvents = false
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

    private func normalizedRestoredPhase(_ phase: GenerationPhase) -> GenerationPhase {
        switch phase {
        case .splitting, .generatingSegments, .concatenating:
            return .idle
        case .idle, .completed, .failed, .cancelled:
            return phase
        }
    }
}
