import Foundation

public enum PythonJobPayload {
    public static func make(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        backendSettings: BackendSettings = .default,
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
            "operation": "generate_segments",
            "backend_version": "2.5",
            "python": backendSettings.indexTTSPythonPath,
            "index_root": backendSettings.indexTTSRootPath,
            "segments": segments.map(\.text),
            "voice": generationSettings.voicePath,
            "output": generationSettings.outputPath,
            "work_dir": workDirectory.path,
            "model_dir": backendSettings.defaultModelDirectoryPath,
            "silence_ms": splitSettings.silenceMilliseconds,
            "generation": generation
        ]

        if generationSettings.device != "auto" {
            payload["device"] = generationSettings.device
        }
        payload["emotion_audio"] = generationSettings.emotionAudio
        payload["emotion_text"] = generationSettings.emotionText
        payload["emotion_vector"] = generationSettings.emotionVector
        if generationSettings.emotionAudio != nil
            || generationSettings.emotionText != nil
            || generationSettings.emotionVector != nil {
            payload["emotion_weight"] = generationSettings.emotionWeight
        }

        return payload
    }

    public static func makeConcatenation(
        audioPaths: [String],
        outputURL: URL,
        splitSettings: SplitSettings,
        backendSettings: BackendSettings = .default,
        workDirectory: URL
    ) -> [String: Any] {
        [
            "operation": "concat_audio",
            "backend_version": "2.5",
            "python": backendSettings.indexTTSPythonPath,
            "index_root": backendSettings.indexTTSRootPath,
            "audio_segments": audioPaths,
            "output": outputURL.path,
            "work_dir": workDirectory.path,
            "silence_ms": splitSettings.silenceMilliseconds
        ]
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
    case backendNotConfigured
    case missingBackendScript(String)
    case pythonNotExecutable(String)

    public var errorDescription: String? {
        switch self {
        case .alreadyRunning:
            "A generation job is already running."
        case .backendNotConfigured:
            "请先在后端设置中选择 IndexTTS 2.5 目录。"
        case let .missingBackendScript(path):
            "缺少后端脚本，请重新安装 TTScc：\(path)"
        case let .pythonNotExecutable(path):
            "找不到可执行的 Python，请检查 IndexTTS 环境：\(path)"
        }
    }
}

public protocol PythonJobRunning: AnyObject {
    @discardableResult
    func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL

    @discardableResult
    func startConcatenation(
        audioPaths: [String],
        splitSettings: SplitSettings,
        outputURL: URL,
        backendSettings: BackendSettings,
        workDirectory suppliedWorkDirectory: URL?,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL

    func cancel()
}

public final class PythonJobRunner: PythonJobRunning {
    struct CommandConfiguration {
        var executableURL: (BackendSettings) -> URL
        var arguments: (URL) -> [String]
        var currentDirectoryURL: (BackendSettings) -> URL

        init(
            executableURL: @escaping (BackendSettings) -> URL = { $0.indexTTSPythonURL },
            arguments: @escaping (URL) -> [String] = { payloadURL in
                [
                    AppPaths.backendScript.path,
                    "--payload",
                    payloadURL.path
                ]
            },
            currentDirectoryURL: @escaping (BackendSettings) -> URL = { $0.indexTTSRootURL }
        ) {
            self.executableURL = executableURL
            self.arguments = arguments
            self.currentDirectoryURL = currentDirectoryURL
        }
    }

    private let commandConfiguration: CommandConfiguration
    private let validateSettings: (BackendSettings) throws -> Void
    private let stateLock = NSLock()
    private var activeProcess: Process?
    private var activeJobID: UUID?
    private var outputBuffer = Data()
    private var activeDidEmitTerminalEvent = false
    private var activeCancelRequested = false

    public init() {
        self.commandConfiguration = CommandConfiguration()
        self.validateSettings = { settings in
            guard settings.indexTTSRootPath.hasPrefix("/") else {
                throw PythonJobRunnerError.backendNotConfigured
            }
            guard FileManager.default.isExecutableFile(atPath: settings.indexTTSPythonPath) else {
                throw PythonJobRunnerError.pythonNotExecutable(settings.indexTTSPythonPath)
            }
            for script in [AppPaths.backendScript, AppPaths.backendAdapterScript] {
                guard FileManager.default.fileExists(atPath: script.path) else {
                    throw PythonJobRunnerError.missingBackendScript(script.path)
                }
            }
        }
    }

    init(commandConfiguration: CommandConfiguration) {
        self.commandConfiguration = commandConfiguration
        self.validateSettings = { _ in }
    }

    @discardableResult
    public func start(
        segments: [Segment],
        splitSettings: SplitSettings,
        generationSettings: GenerationSettings,
        backendSettings: BackendSettings = .default,
        workDirectory suppliedWorkDirectory: URL? = nil,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        stateLock.lock()
        if activeProcess != nil {
            stateLock.unlock()
            throw PythonJobRunnerError.alreadyRunning
        }
        stateLock.unlock()

        try validateSettings(backendSettings)
        let workDirectory = suppliedWorkDirectory ?? AppPaths.applicationSupportDirectory
            .appendingPathComponent("Jobs", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)

        let payload = PythonJobPayload.make(
            segments: segments,
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            backendSettings: backendSettings,
            workDirectory: workDirectory
        )
        let payloadURL = workDirectory.appendingPathComponent("payload.json")
        let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try payloadData.write(to: payloadURL, options: .atomic)

        return try startProcess(payloadURL: payloadURL, backendSettings: backendSettings, jobID: UUID(), onEvent: onEvent)
    }

    @discardableResult
    public func startConcatenation(
        audioPaths: [String],
        splitSettings: SplitSettings,
        outputURL: URL,
        backendSettings: BackendSettings = .default,
        workDirectory suppliedWorkDirectory: URL? = nil,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        stateLock.lock()
        if activeProcess != nil {
            stateLock.unlock()
            throw PythonJobRunnerError.alreadyRunning
        }
        stateLock.unlock()

        try validateSettings(backendSettings)
        let workDirectory = suppliedWorkDirectory ?? outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)

        let payload = PythonJobPayload.makeConcatenation(
            audioPaths: audioPaths,
            outputURL: outputURL,
            splitSettings: splitSettings,
            backendSettings: backendSettings,
            workDirectory: workDirectory
        )
        let payloadURL = workDirectory.appendingPathComponent("concat-payload.json")
        let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        try payloadData.write(to: payloadURL, options: .atomic)

        return try startProcess(payloadURL: payloadURL, backendSettings: backendSettings, jobID: UUID(), onEvent: onEvent)
    }

    private func startProcess(
        payloadURL: URL,
        backendSettings: BackendSettings,
        jobID: UUID,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) throws -> URL {
        let pipe = Pipe()
        let process = Process()
        process.executableURL = commandConfiguration.executableURL(backendSettings)
        process.arguments = commandConfiguration.arguments(payloadURL)
        process.currentDirectoryURL = commandConfiguration.currentDirectoryURL(backendSettings)
        process.standardOutput = pipe
        process.standardError = pipe

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            self?.processOutput(data, jobID: jobID, onEvent: onEvent)
        }

        process.terminationHandler = { [weak self, weak pipe] terminatedProcess in
            let readHandle = pipe?.fileHandleForReading
            readHandle?.readabilityHandler = nil
            if let remainingData = readHandle?.readDataToEndOfFile(), !remainingData.isEmpty {
                self?.processOutput(remainingData, jobID: jobID, onEvent: onEvent)
            }
            self?.flushOutput(jobID: jobID, onEvent: onEvent)
            self?.emitTerminationFailureIfNeeded(process: terminatedProcess, jobID: jobID, onEvent: onEvent)
            self?.clearActiveProcess(jobID: jobID)
        }

        stateLock.lock()
        if activeProcess != nil {
            stateLock.unlock()
            pipe.fileHandleForReading.readabilityHandler = nil
            throw PythonJobRunnerError.alreadyRunning
        }
        activeProcess = process
        activeJobID = jobID
        outputBuffer = Data()
        activeDidEmitTerminalEvent = false
        activeCancelRequested = false
        stateLock.unlock()

        do {
            try process.run()
        } catch {
            clearActiveProcess(jobID: jobID)
            throw error
        }

        return payloadURL.deletingLastPathComponent()
    }

    public func cancel() {
        let process = stateLock.withLock {
            let process = activeProcess?.isRunning == true ? activeProcess : nil
            if process != nil {
                activeCancelRequested = true
            }
            return process
        }

        guard let process else { return }
        process.terminate()
    }

    private func processOutput(_ data: Data, jobID: UUID, onEvent: @escaping @MainActor (JobEvent) -> Void) {
        let events = stateLock.withLock {
            guard activeJobID == jobID else { return [JobEvent]() }
            outputBuffer.append(data)
            let events = extractCompleteLineEvents()
            markTerminalEvents(events)
            return events
        }
        emit(events, onEvent: onEvent)
    }

    private func flushOutput(jobID: UUID, onEvent: @escaping @MainActor (JobEvent) -> Void) {
        let events = stateLock.withLock {
            guard activeJobID == jobID else { return [JobEvent]() }
            guard !outputBuffer.isEmpty else { return [JobEvent]() }
            let event = event(from: outputBuffer)
            outputBuffer.removeAll()
            let events = event.map { [$0] } ?? []
            markTerminalEvents(events)
            return events
        }
        emit(events, onEvent: onEvent)
    }

    private func emitTerminationFailureIfNeeded(
        process: Process,
        jobID: UUID,
        onEvent: @escaping @MainActor (JobEvent) -> Void
    ) {
        let event = stateLock.withLock {
            guard activeJobID == jobID else { return nil as JobEvent? }
            guard process.terminationStatus != 0 else { return nil }
            guard !activeCancelRequested else { return nil }
            guard !activeDidEmitTerminalEvent else { return nil }
            activeDidEmitTerminalEvent = true
            return JobEvent(
                type: "job_failed",
                message: "Backend exited with exit code \(process.terminationStatus)."
            )
        }

        if let event {
            emit([event], onEvent: onEvent)
        }
    }

    private func clearActiveProcess(jobID: UUID) {
        stateLock.withLock {
            guard activeJobID == jobID else { return }
            activeProcess = nil
            activeJobID = nil
            outputBuffer.removeAll()
            activeDidEmitTerminalEvent = false
            activeCancelRequested = false
        }
    }

    private func extractCompleteLineEvents() -> [JobEvent] {
        var events: [JobEvent] = []
        while let newlineIndex = outputBuffer.firstIndex(of: 0x0A) {
            let lineData = outputBuffer[..<newlineIndex]
            outputBuffer.removeSubrange(...newlineIndex)
            if let event = event(from: Data(lineData)) {
                events.append(event)
            }
        }
        return events
    }

    private func event(from data: Data) -> JobEvent? {
        guard let line = String(data: data, encoding: .utf8) else {
            return nil
        }

        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if let event = JobEventParser.parseLine(trimmed) {
            return event
        }

        guard !trimmed.isEmpty else { return nil }
        if trimmed.first == "{" {
            return JobEvent(type: "log", message: "Failed to decode backend event: \(trimmed)")
        }
        return JobEvent(type: "log", message: trimmed)
    }

    private func markTerminalEvents(_ events: [JobEvent]) {
        if events.contains(where: { $0.type == "job_completed" || $0.type == "job_failed" }) {
            activeDidEmitTerminalEvent = true
        }
    }

    private func emit(_ events: [JobEvent], onEvent: @escaping @MainActor (JobEvent) -> Void) {
        for event in events {
            Task { @MainActor in
                onEvent(event)
            }
        }
    }
}

private extension NSLock {
    func withLock<Result>(_ body: () -> Result) -> Result {
        lock()
        defer { unlock() }
        return body()
    }
}
