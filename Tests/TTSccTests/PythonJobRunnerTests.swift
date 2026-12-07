import XCTest
@testable import TTScc

final class PythonJobRunnerTests: XCTestCase {
    func testUnconfiguredBackendFailsBeforeCreatingJobFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let runner = PythonJobRunner()
        XCTAssertThrowsError(try runner.start(
            segments: [Segment(text: "测试")], splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(), backendSettings: .default,
            workDirectory: directory, onEvent: { _ in }
        )) { error in
            XCTAssertEqual(error as? PythonJobRunnerError, .backendNotConfigured)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testRunnerConvertsPlainProcessOutputToLogEvents() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scriptURL = directory.appendingPathComponent("plain-output.sh")
        let script = """
        #!/bin/sh
        echo "plain stdout"
        echo "plain stderr" >&2
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = PythonJobRunner(
            commandConfiguration: .init(
                executableURL: { _ in URL(fileURLWithPath: "/bin/sh") },
                arguments: { _ in [scriptURL.path] },
                currentDirectoryURL: { _ in directory }
            )
        )
        let expectation = expectation(description: "plain output is delivered as log events")
        expectation.expectedFulfillmentCount = 2
        var logMessages: [String] = []
        var settings = GenerationSettings()
        settings.voicePath = "/tmp/voice.wav"
        settings.outputPath = "/tmp/output.wav"

        try runner.start(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: settings,
            workDirectory: directory.appendingPathComponent("job", isDirectory: true)
        ) { event in
            if event.type == "log", let message = event.message {
                logMessages.append(message)
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 2)
        XCTAssertEqual(Set(logMessages), ["plain stdout", "plain stderr"])
    }

    func testRunnerSynthesizesFailureWhenProcessExitsNonZeroWithoutFailureEvent() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scriptURL = directory.appendingPathComponent("fail-without-event.sh")
        let script = """
        #!/bin/sh
        echo "backend crashed" >&2
        exit 7
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = PythonJobRunner(
            commandConfiguration: .init(
                executableURL: { _ in URL(fileURLWithPath: "/bin/sh") },
                arguments: { _ in [scriptURL.path] },
                currentDirectoryURL: { _ in directory }
            )
        )
        let expectation = expectation(description: "non-zero exit emits job_failed")
        var failureMessage: String?
        var settings = GenerationSettings()
        settings.voicePath = "/tmp/voice.wav"
        settings.outputPath = "/tmp/output.wav"

        try runner.start(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: settings,
            workDirectory: directory.appendingPathComponent("job", isDirectory: true)
        ) { event in
            if event.type == "job_failed" {
                failureMessage = event.message
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 2)
        XCTAssertTrue(failureMessage?.contains("exit code 7") == true)
    }

    func testRunnerPreservesBackendFailureEventEmittedAtProcessExit() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scriptURL = directory.appendingPathComponent("backend-failure.sh")
        let script = """
        #!/bin/sh
        printf '{"type":"job_failed","message":"specific backend failure"}\\n'
        exit 1
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = PythonJobRunner(
            commandConfiguration: .init(
                executableURL: { _ in URL(fileURLWithPath: "/bin/sh") },
                arguments: { _ in [scriptURL.path] },
                currentDirectoryURL: { _ in directory }
            )
        )
        let expectation = expectation(description: "backend job_failed is delivered")
        var failureMessages: [String] = []
        var settings = GenerationSettings()
        settings.voicePath = "/tmp/voice.wav"
        settings.outputPath = "/tmp/output.wav"

        try runner.start(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: settings,
            workDirectory: directory.appendingPathComponent("job", isDirectory: true)
        ) { event in
            if event.type == "job_failed", let message = event.message {
                failureMessages.append(message)
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 2)
        XCTAssertEqual(failureMessages, ["specific backend failure"])
    }

    func testMalformedJsonLineIsReportedAsParseFailureLog() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scriptURL = directory.appendingPathComponent("malformed-json.sh")
        let script = """
        #!/bin/sh
        echo '{"type":"job_started","total":'
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = PythonJobRunner(
            commandConfiguration: .init(
                executableURL: { _ in URL(fileURLWithPath: "/bin/sh") },
                arguments: { _ in [scriptURL.path] },
                currentDirectoryURL: { _ in directory }
            )
        )
        let expectation = expectation(description: "malformed JSON is reported")
        var logMessage: String?
        var settings = GenerationSettings()
        settings.voicePath = "/tmp/voice.wav"
        settings.outputPath = "/tmp/output.wav"

        try runner.start(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: settings,
            workDirectory: directory.appendingPathComponent("job", isDirectory: true)
        ) { event in
            if event.type == "log", event.message?.contains("Failed to decode backend event") == true {
                logMessage = event.message
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: 2)
        XCTAssertTrue(logMessage?.contains("job_started") == true)
    }

    func testCancelKeepsRunnerBusyUntilProcessTerminates() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scriptURL = directory.appendingPathComponent("slow-terminate.sh")
        let script = """
        #!/bin/sh
        trap 'sleep 1; exit 0' TERM
        while true; do
          sleep 1
        done
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = PythonJobRunner(
            commandConfiguration: .init(
                executableURL: { _ in URL(fileURLWithPath: "/bin/sh") },
                arguments: { _ in [scriptURL.path] },
                currentDirectoryURL: { _ in directory }
            )
        )

        var settings = GenerationSettings()
        settings.voicePath = "/tmp/voice.wav"
        settings.outputPath = "/tmp/output.wav"

        try runner.start(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: settings,
            workDirectory: directory.appendingPathComponent("job-1", isDirectory: true)
        ) { _ in }

        runner.cancel()

        XCTAssertThrowsError(
            try runner.start(
                segments: [Segment(text: "第二段。")],
                splitSettings: SplitSettings(),
                generationSettings: settings,
                workDirectory: directory.appendingPathComponent("job-2", isDirectory: true)
            ) { _ in }
        ) { error in
            XCTAssertEqual(error as? PythonJobRunnerError, .alreadyRunning)
        }
    }

    func testPayloadMapsSettingsToBackendKeys() {
        let workDirectory = URL(fileURLWithPath: "/tmp/ttscc-job", isDirectory: true)
        let backendSettings = BackendSettings(
            indexTTSRootPath: "/tmp/index-tts",
            modelDirectoryPath: "/tmp/backend-model"
        )
        let splitSettings = SplitSettings(minCharacters: 1, maxCharacters: 100, silenceMilliseconds: 375)
        var generationSettings = GenerationSettings()
        generationSettings.voicePath = "/tmp/voice.wav"
        generationSettings.outputPath = "/tmp/output.wav"
        generationSettings.modelDirectory = "/tmp/model"
        generationSettings.device = "cpu"
        generationSettings.temperature = 0.8
        generationSettings.topP = 0.9
        generationSettings.topK = 40
        generationSettings.numBeams = 3
        generationSettings.repetitionPenalty = 1.2
        generationSettings.lengthPenalty = 0.7
        generationSettings.maxMelTokens = 512

        let payload = PythonJobPayload.make(
            segments: [Segment(text: "第一段。")],
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            backendSettings: backendSettings,
            workDirectory: workDirectory
        )

        XCTAssertEqual(payload["operation"] as? String, "generate_segments")
        XCTAssertEqual(payload["backend_version"] as? String, "2.5")
        XCTAssertEqual(payload["python"] as? String, "/tmp/index-tts/.venv/bin/python")
        XCTAssertEqual(payload["index_root"] as? String, "/tmp/index-tts")
        XCTAssertEqual(payload["segments"] as? [String], ["第一段。"])
        XCTAssertEqual(payload["voice"] as? String, "/tmp/voice.wav")
        XCTAssertEqual(payload["output"] as? String, "/tmp/output.wav")
        XCTAssertEqual(payload["work_dir"] as? String, workDirectory.path)
        XCTAssertEqual(payload["model_dir"] as? String, "/tmp/backend-model")
        XCTAssertEqual(payload["device"] as? String, "cpu")
        XCTAssertEqual(payload["silence_ms"] as? Int, 375)

        let generation = payload["generation"] as? [String: Any]
        XCTAssertEqual(generation?["temperature"] as? Double, 0.8)
        XCTAssertEqual(generation?["top_p"] as? Double, 0.9)
        XCTAssertEqual(generation?["top_k"] as? Int, 40)
        XCTAssertEqual(generation?["num_beams"] as? Int, 3)
        XCTAssertEqual(generation?["repetition_penalty"] as? Double, 1.2)
        XCTAssertEqual(generation?["length_penalty"] as? Double, 0.7)
        XCTAssertEqual(generation?["max_mel_tokens"] as? Int, 512)
    }

    func testPayloadUsesIndexTTS25Runtime() {
        let backendSettings = BackendSettings(
            indexTTSRootPath: "/tmp/index-tts-2.5",
            modelDirectoryPath: "/tmp/checkpoints_25"
        )

        let payload = PythonJobPayload.make(
            segments: [Segment(text: "二点五。")],
            splitSettings: SplitSettings(),
            generationSettings: GenerationSettings(),
            backendSettings: backendSettings,
            workDirectory: URL(fileURLWithPath: "/tmp/ttscc-job", isDirectory: true)
        )

        XCTAssertEqual(payload["backend_version"] as? String, "2.5")
        XCTAssertEqual(payload["python"] as? String, "/tmp/index-tts-2.5/.venv/bin/python")
        XCTAssertEqual(payload["index_root"] as? String, "/tmp/index-tts-2.5")
        XCTAssertEqual(payload["model_dir"] as? String, "/tmp/checkpoints_25")
    }

    func testSavedDeviceSettingsMigrateCUDAAndPreserveSupportedChoices() throws {
        for (saved, expected) in [("cuda", "auto"), ("auto", "auto"), ("mps", "mps"), ("cpu", "cpu")] {
            let data = try JSONSerialization.data(withJSONObject: ["device": saved])
            let settings = try JSONDecoder().decode(GenerationSettings.self, from: data)
            XCTAssertEqual(settings.device, expected)
            let payload = PythonJobPayload.make(
                segments: [Segment(text: "测试。")],
                splitSettings: SplitSettings(),
                generationSettings: settings,
                backendSettings: BackendSettings(indexTTSRootPath: "/tmp/index-tts"),
                workDirectory: URL(fileURLWithPath: "/tmp/ttscc-job", isDirectory: true)
            )
            XCTAssertEqual(payload["device"] as? String, expected == "auto" ? nil : expected)
        }
    }

    func testDefaultGenerationSettingsUseExplicitDefaultsAndAutomaticDevice() {
        let settings = GenerationSettings()

        XCTAssertEqual(settings.device, "auto")
        XCTAssertEqual(settings.temperature, 1.0)
        XCTAssertEqual(settings.topP, 0.8)
        XCTAssertEqual(settings.topK, 30)
        XCTAssertEqual(settings.numBeams, 3)
        XCTAssertEqual(settings.repetitionPenalty, 10.0)
        XCTAssertEqual(settings.lengthPenalty, 1.0)
        XCTAssertEqual(settings.maxMelTokens, 600)
        XCTAssertEqual(settings.emotionWeight, 1.0)
    }

    func testPayloadOmitsAutomaticDeviceAndUsesDefaultGenerationParameters() {
        let workDirectory = URL(fileURLWithPath: "/tmp/ttscc-job", isDirectory: true)
        var generationSettings = GenerationSettings()
        generationSettings.voicePath = "/tmp/voice.wav"
        generationSettings.outputPath = "/tmp/output.wav"

        let payload = PythonJobPayload.make(
            segments: [Segment(text: "第一段。")],
            splitSettings: SplitSettings(),
            generationSettings: generationSettings,
            backendSettings: BackendSettings(indexTTSRootPath: "/tmp/index-tts"),
            workDirectory: workDirectory
        )

        XCTAssertNil(payload["device"])
        XCTAssertNil(payload["emotion_weight"])
        let generation = payload["generation"] as? [String: Any]
        XCTAssertEqual(generation?["temperature"] as? Double, 1.0)
        XCTAssertEqual(generation?["top_p"] as? Double, 0.8)
        XCTAssertEqual(generation?["top_k"] as? Int, 30)
        XCTAssertEqual(generation?["num_beams"] as? Int, 3)
        XCTAssertEqual(generation?["repetition_penalty"] as? Double, 10.0)
        XCTAssertEqual(generation?["length_penalty"] as? Double, 1.0)
        XCTAssertEqual(generation?["max_mel_tokens"] as? Int, 600)
    }

    func testConcatPayloadUsesSelectedAudioSegmentsAndManagedOutput() {
        let workDirectory = URL(fileURLWithPath: "/tmp/ttscc-project", isDirectory: true)
        let backendSettings = BackendSettings(indexTTSRootPath: "/tmp/index-tts")
        let splitSettings = SplitSettings(silenceMilliseconds: 325)
        let outputURL = workDirectory.appendingPathComponent("combined.wav")

        let payload = PythonJobPayload.makeConcatenation(
            audioPaths: ["/tmp/segment-1.wav", "/tmp/segment-3.wav"],
            outputURL: outputURL,
            splitSettings: splitSettings,
            backendSettings: backendSettings,
            workDirectory: workDirectory
        )

        XCTAssertEqual(payload["operation"] as? String, "concat_audio")
        XCTAssertEqual(payload["python"] as? String, "/tmp/index-tts/.venv/bin/python")
        XCTAssertEqual(payload["index_root"] as? String, "/tmp/index-tts")
        XCTAssertEqual(payload["audio_segments"] as? [String], ["/tmp/segment-1.wav", "/tmp/segment-3.wav"])
        XCTAssertEqual(payload["output"] as? String, outputURL.path)
        XCTAssertEqual(payload["work_dir"] as? String, workDirectory.path)
        XCTAssertEqual(payload["silence_ms"] as? Int, 325)
    }

    func testPayloadIncludesEmotionFields() {
        let workDirectory = URL(fileURLWithPath: "/tmp/ttscc-job", isDirectory: true)
        let splitSettings = SplitSettings()
        var generationSettings = GenerationSettings()
        generationSettings.voicePath = "/tmp/voice.wav"
        generationSettings.outputPath = "/tmp/output.wav"
        generationSettings.emotionAudio = "/tmp/emotion.wav"
        generationSettings.emotionText = "calm"
        generationSettings.emotionVector = "[0.1,0.2]"
        generationSettings.emotionWeight = 0.6

        let payload = PythonJobPayload.make(
            segments: [Segment(text: "第一段。")],
            splitSettings: splitSettings,
            generationSettings: generationSettings,
            backendSettings: BackendSettings(indexTTSRootPath: "/tmp/index-tts"),
            workDirectory: workDirectory
        )

        let generation = payload["generation"] as? [String: Any]
        XCTAssertEqual(generation?["top_p"] as? Double, 0.8)
        XCTAssertEqual(payload["emotion_audio"] as? String, "/tmp/emotion.wav")
        XCTAssertEqual(payload["emotion_text"] as? String, "calm")
        XCTAssertEqual(payload["emotion_vector"] as? String, "[0.1,0.2]")
        XCTAssertEqual(payload["emotion_weight"] as? Double, 0.6)
    }

    func testParserDecodesJsonEventsAndIgnoresProgressLines() {
        let parsed = JobEventParser.parseLine(#"{"type":"segment_completed","index":1,"total":1}"#)

        XCTAssertEqual(parsed?.type, "segment_completed")
        XCTAssertEqual(parsed?.index, 1)
        XCTAssertEqual(parsed?.total, 1)
        XCTAssertNil(JobEventParser.parseLine("100%|████| 25/25"))
    }
}
