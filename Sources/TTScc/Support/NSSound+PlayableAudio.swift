import AppKit

extension NSSound: PlayableAudio {
    var isAudioPlaying: Bool {
        isPlaying
    }

    func playAudio() {
        play()
    }

    func pauseAudio() {
        pause()
    }

    func resumeAudio() {
        resume()
    }

    func stopAudio() {
        stop()
    }
}
