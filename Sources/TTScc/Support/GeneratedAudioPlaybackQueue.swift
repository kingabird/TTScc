struct GeneratedAudioPlaybackQueue {
    private var pendingAudioIDs: [GeneratedAudio.ID] = []

    mutating func start(
        from audioID: GeneratedAudio.ID,
        playableAudioIDs: [GeneratedAudio.ID]
    ) {
        guard let startIndex = playableAudioIDs.firstIndex(of: audioID) else {
            pendingAudioIDs = []
            return
        }

        pendingAudioIDs = Array(playableAudioIDs.dropFirst(startIndex + 1))
    }

    mutating func nextAudioID() -> GeneratedAudio.ID? {
        guard !pendingAudioIDs.isEmpty else { return nil }
        return pendingAudioIDs.removeFirst()
    }

    mutating func stop() {
        pendingAudioIDs = []
    }
}
