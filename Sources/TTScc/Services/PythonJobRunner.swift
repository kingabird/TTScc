import Foundation

public enum PythonJobPayload {
    public static func make(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        workDirectory: URL
    ) -> [String: Any] {
        var generation: [String: Any] = [:]
        generation["temperature"] = generationSettings.temperature
        generation["top_p"] = generationSettings.topP
        generation["top_k"] = generationSettings.topK
        generation["num_beams"] = generationSettings.numBeams
        generation["repetition_penalty"] = generationSettings.repetitionPenalty
        generation["length_penalty"] = generationSettings.lengthPenalty
        generation["max_mel_tokens"] = generationSettings.maxMelTokens

        var payload: [String: Any] = [
            "python": AppPaths.indexTTSPython.path,
            "index_root": AppPaths.indexTTSRoot.path,
            "segments": segments.map(\.text),
            "voice": generationSettings.voicePath,
            "output": generationSettings.outputPath,
            "work_dir": workDirectory.path,
            "model_dir": generationSettings.modelDirectory,
            "device": generationSettings.device,
            "silence_ms": splitSettings.silenceMilliseconds,
            "generation": generation
        ]

        payload["emotion_audio"] = generationSettings.emotionAudio
        payload["emotion_text"] = generationSettings.emotionText
        payload["emotion_vector"] = generationSettings.emotionVector
        payload["emotion_weight"] = generationSettings.emotionWeight

        return payload
    }
}

public enum JobEventParser {
    public static func parseLine(_ line: String) -> JobEvent? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.first == "{" else { return nil }
        guard let data = trimmed.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(JobEvent.self, from: data)
    }
}

public enum PythonJobRunnerError: LocalizedError, Equatable {
    case alreadyRunning

    public var errorDescription: String? {
        switch self {
        case .alreadyRunning:
            "A generation job is already running."
        }
    }
}

public protocol PythonJobRunning: AnyObject {
    @discardableResult
    func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL

    func cancel()
}

public final class PythonJobRunner: PythonJobRunning {
    private var activeProcess: Process?
    private var outputBuffer = Data()
    private let outputQueue = DispatchQueue(label: "ttscc.python-job-runner.output")

    public init() { }

    @discardableResult
    public func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        workDirectory suppliedWorkDirectory: URL? = nil,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        if activeProcess?.isRunning == true {
            throw PythonJobRunnerError.alreadyRunning
        }

        let workDirectory = suppliedWorkDirectory ?? AppPaths.applicationSupportDirectory
            .appendingPathComponent("Jobs", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)

        let payload = PythonJobPayload.make(
            segments: segments,
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            workDirectory: workDirectory
        )
        let payloadURL = workDirectory.appendingPathComponent("payload.json")
        let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try payloadData.write(to: payloadURL, options: .atomic)

        let pipe = Pipe()
        let process = Process()
        process.executableURL = AppPaths.indexTTSPython
        process.arguments = [
            AppPaths.backendScript.path,
            "--payload",
            payloadURL.path
        ]
        process.currentDirectoryURL = AppPaths.indexTTSRoot
        process.standardOutput = pipe
        process.standardError = pipe

        outputQueue.sync {
            outputBuffer = Data()
        }

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            self?.processOutput(data, onEvent: onEvent)
        }

        process.terminationHandler = { [weak self, weak pipe] _ in
            pipe?.fileHandleForReading.readabilityHandler = nil
            self?.flushOutput(onEvent: onEvent)
            self?.activeProcess = nil
        }

        activeProcess = process
        try process.run()
        return workDirectory
    }

    public func cancel() {
        guard let process = activeProcess, process.isRunning else {
            activeProcess = nil
            return
        }
        process.terminate()
        activeProcess = nil
    }

    private func processOutput(_ data: Data, onEvent: @escaping @MainActor (JobEvent) -> Void) {
        outputQueue.async { [weak self] in
            guard let self else { return }
            self.outputBuffer.append(data)
            self.emitCompleteLines(onEvent: onEvent)
        }
    }

    private func flushOutput(onEvent: @escaping @MainActor (JobEvent) -> Void) {
        outputQueue.async { [weak self] in
            guard let self else { return }
            if !self.outputBuffer.isEmpty {
                self.emitLineData(self.outputBuffer, onEvent: onEvent)
                self.outputBuffer.removeAll()
            }
        }
    }

    private func emitCompleteLines(onEvent: @escaping @MainActor (JobEvent) -> Void) {
        while let newlineIndex = outputBuffer.firstIndex(of: 0x0A) {
            let lineData = outputBuffer[..<newlineIndex]
            outputBuffer.removeSubrange(...newlineIndex)
            emitLineData(Data(lineData), onEvent: onEvent)
        }
    }

    private func emitLineData(_ data: Data, onEvent: @escaping @MainActor (JobEvent) -> Void) {
        guard let line = String(data: data, encoding: .utf8),
              let event = JobEventParser.parseLine(line)
        else {
            return
        }

        Task { @MainActor in
            onEvent(event)
        }
    }
}
