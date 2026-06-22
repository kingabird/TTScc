import Foundation

enum AppPaths {
    static let indexTTSRoot = URL(fileURLWithPath: "/path/to/index-tts", isDirectory: true)
    static let indexTTSPython = URL(fileURLWithPath: "/path/to/index-tts/.venv/bin/python")
    static let defaultModelDirectory = URL(fileURLWithPath: "/path/to/index-tts/checkpoints", isDirectory: true)
    static let backendScript = URL(fileURLWithPath: "/path/to/TTScc/backend/ttscc_backend.py")

    static var applicationSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("TTScc", isDirectory: true)
    }

    static var recentTaskFile: URL {
        applicationSupportDirectory.appendingPathComponent("recent-task.json")
    }
}
