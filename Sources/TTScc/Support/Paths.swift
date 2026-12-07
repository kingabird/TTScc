import Foundation
import TTSccBackendResources

enum AppPaths {
    static var backendScript: URL {
        resolveBackendScript(environment: ProcessInfo.processInfo.environment)
    }

    static func resolveBackendScript(environment: [String: String]) -> URL {
        if let override = environment["TTSCC_BACKEND_SCRIPT"], !override.isEmpty {
            return URL(fileURLWithPath: override)
        }
        return BackendResources.directoryURL.appendingPathComponent("ttscc_backend.py")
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
}
