import Foundation

enum AudioExportActions {
    static func exportFinalAudio(from store: TaskStore, onResult: (String?) -> Void) {
        guard let url = FilePanel.saveWAV(defaultName: "ttscc-combined.wav") else { return }
        do {
            try store.exportFinalAudio(to: url)
            onResult(nil)
        } catch {
            onResult(error.localizedDescription)
        }
    }

    static func exportGeneratedAudios(
        from store: TaskStore,
        includeAll: Bool,
        onResult: (String?) -> Void
    ) {
        guard let directory = FilePanel.openDirectory() else { return }
        do {
            try store.exportSelectedGeneratedAudios(to: directory, includeAll: includeAll)
            onResult(nil)
        } catch {
            onResult(error.localizedDescription)
        }
    }
}
