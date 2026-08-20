import Foundation

enum AppPaths {
    static let defaultIndexTTSRoot = URL(fileURLWithPath: "/path/to/index-tts", isDirectory: true)
    static let defaultIndexTTS25Root = URL(fileURLWithPath: "/path/to/index-tts-2.5", isDirectory: true)
    static let indexTTSRoot = defaultIndexTTSRoot
    static let indexTTSPython = defaultIndexTTSRoot
        .appendingPathComponent(".venv", isDirectory: true)
        .appendingPathComponent("bin", isDirectory: true)
        .appendingPathComponent("python")
    static let defaultModelDirectory = defaultIndexTTSRoot.appendingPathComponent("checkpoints", isDirectory: true)
    static var backendScript: URL {
        if let override = ProcessInfo.processInfo.environment["TTSCC_BACKEND_SCRIPT"], !override.isEmpty {
            return URL(fileURLWithPath: override)
        }

        let fallback = URL(fileURLWithPath: "/path/to/TTScc/backend/ttscc_backend.py")
        let searchRoots = [
            FileManager.default.currentDirectoryPath,
            Bundle.main.bundleURL.path
        ]

        for root in searchRoots {
            if let script = findBackendScript(startingAt: URL(fileURLWithPath: root)) {
                return script
            }
        }

        return fallback
    }

    static var backendAdapterScript: URL {
        backendScript.deletingLastPathComponent().appendingPathComponent("ttscc_indextts_adapter.py")
    }

    static var applicationSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("TTScc", isDirectory: true)
    }

    static var projectLibraryFile: URL {
        applicationSupportDirectory.appendingPathComponent("projects.json")
    }

    static var voicePresetsFile: URL {
        applicationSupportDirectory.appendingPathComponent("voice-presets.json")
    }

    static var backendSettingsFile: URL {
        applicationSupportDirectory.appendingPathComponent("backend-settings.json")
    }

    static var voiceStorageDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("voices", isDirectory: true)
    }

    static var projectStorageDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("projects", isDirectory: true)
    }

    static func projectDirectory(projectID: UUID, root: URL = projectStorageDirectory) -> URL {
        root.appendingPathComponent(projectID.uuidString, isDirectory: true)
    }

    static func projectAudioDirectory(projectID: UUID, root: URL = projectStorageDirectory) -> URL {
        projectDirectory(projectID: projectID, root: root)
            .appendingPathComponent("audio", isDirectory: true)
    }

    private static func findBackendScript(startingAt startURL: URL) -> URL? {
        var current = startURL.standardizedFileURL
        let fileManager = FileManager.default

        for _ in 0..<8 {
            let candidate = current
                .appendingPathComponent("backend", isDirectory: true)
                .appendingPathComponent("ttscc_backend.py")
            if fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }

            let parent = current.deletingLastPathComponent()
            if parent.path == current.path {
                return nil
            }
            current = parent
        }

        return nil
    }
}
