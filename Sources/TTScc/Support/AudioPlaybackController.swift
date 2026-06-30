import Foundation

protocol PlayableAudio: AnyObject {
    var isAudioPlaying: Bool { get }
    var duration: TimeInterval { get }
    var currentTime: TimeInterval { get set }
    func playAudio()
    func pauseAudio()
    func resumeAudio()
    func stopAudio()
}

final class AudioPlaybackController {
    private var currentAudio: PlayableAudio?
    private var currentID: AnyHashable?
    private var isCurrentAudioPlaying = false

    init() { }

    func play(_ audio: PlayableAudio) {
        currentAudio?.stopAudio()
        currentAudio = audio
        currentID = ObjectIdentifier(audio)
        audio.playAudio()
        isCurrentAudioPlaying = true
    }

    func play(_ audio: PlayableAudio, id: AnyHashable, startProgress: Double) {
        let clampedProgress = min(1, max(0, startProgress))
        let targetAudio: PlayableAudio

        if currentID == id, let currentAudio {
            targetAudio = currentAudio
        } else {
            currentAudio?.stopAudio()
            currentAudio = audio
            currentID = id
            targetAudio = audio
        }

        targetAudio.currentTime = targetAudio.duration * clampedProgress
        targetAudio.playAudio()
        isCurrentAudioPlaying = true
    }

    @discardableResult
    func toggle(_ audio: PlayableAudio) -> Bool {
        toggle(audio, id: ObjectIdentifier(audio))
    }

    @discardableResult
    func toggle(_ audio: PlayableAudio, id: AnyHashable) -> Bool {
        if let isPlaying = toggleCurrent(id: id) {
            return isPlaying
        }

        currentAudio?.stopAudio()
        currentAudio = audio
        currentID = id
        audio.playAudio()
        isCurrentAudioPlaying = true
        return true
    }

    @discardableResult
    func toggleCurrent(id: AnyHashable) -> Bool? {
        refreshPlaybackState()
        guard currentID == id, let currentAudio else { return nil }
        return toggleLoadedAudio(currentAudio)
    }

    func isPlaying(_ audio: PlayableAudio) -> Bool {
        isPlaying(id: ObjectIdentifier(audio))
    }

    func isPlaying(id: AnyHashable) -> Bool {
        currentID == id && isCurrentAudioPlaying
    }

    func hasCurrentAudio(id: AnyHashable) -> Bool {
        currentID == id && currentAudio != nil
    }

    func progress(id: AnyHashable) -> Double {
        guard currentID == id,
              let currentAudio,
              currentAudio.duration > 0 else { return 0 }

        return min(1, max(0, currentAudio.currentTime / currentAudio.duration))
    }

    func refreshPlaybackState() {
        guard let currentAudio else { return }
        if isCurrentAudioPlaying && !currentAudio.isAudioPlaying {
            self.currentAudio = nil
            currentID = nil
            isCurrentAudioPlaying = false
        }
    }

    func stop() {
        currentAudio?.stopAudio()
        currentAudio = nil
        currentID = nil
        isCurrentAudioPlaying = false
    }

    private func toggleLoadedAudio(_ audio: PlayableAudio) -> Bool {
        if isCurrentAudioPlaying {
            audio.pauseAudio()
            isCurrentAudioPlaying = false
        } else {
            audio.resumeAudio()
            isCurrentAudioPlaying = true
        }
        return isCurrentAudioPlaying
    }
}
