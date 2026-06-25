import Foundation

protocol PlayableAudio: AnyObject {
    func playAudio()
    func stopAudio()
}

final class AudioPlaybackController {
    private var currentAudio: PlayableAudio?

    init() { }

    func play(_ audio: PlayableAudio) {
        currentAudio?.stopAudio()
        currentAudio = audio
        audio.playAudio()
    }

    func stop() {
        currentAudio?.stopAudio()
        currentAudio = nil
    }
}
