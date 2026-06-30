import XCTest
@testable import TTScc

final class AudioPlaybackControllerTests: XCTestCase {
    func testStartingNewPlaybackStopsPreviousAudio() {
        let controller = AudioPlaybackController()
        let first = SpyPlayableAudio()
        let second = SpyPlayableAudio()

        controller.play(first)
        controller.play(second)

        XCTAssertEqual(first.playCount, 1)
        XCTAssertEqual(first.stopCount, 1)
        XCTAssertEqual(second.playCount, 1)
        XCTAssertEqual(second.stopCount, 0)
    }

    func testTogglingCurrentAudioPausesAndResumesSameAudio() {
        let controller = AudioPlaybackController()
        let audio = SpyPlayableAudio()

        controller.toggle(audio)
        controller.toggle(audio)
        controller.toggle(audio)

        XCTAssertEqual(audio.playCount, 1)
        XCTAssertEqual(audio.pauseCount, 1)
        XCTAssertEqual(audio.resumeCount, 1)
        XCTAssertEqual(audio.stopCount, 0)
        XCTAssertTrue(controller.isPlaying(audio))
    }

    func testPlayingDifferentAudioStopsPausedCurrentAudio() {
        let controller = AudioPlaybackController()
        let first = SpyPlayableAudio()
        let second = SpyPlayableAudio()

        controller.toggle(first)
        controller.toggle(first)
        controller.toggle(second)

        XCTAssertEqual(first.playCount, 1)
        XCTAssertEqual(first.pauseCount, 1)
        XCTAssertEqual(first.stopCount, 1)
        XCTAssertEqual(second.playCount, 1)
        XCTAssertTrue(controller.isPlaying(second))
    }

    func testTogglingSameIdentifierPausesExistingAudioWithoutStartingReplacement() {
        let controller = AudioPlaybackController()
        let first = SpyPlayableAudio()
        let replacement = SpyPlayableAudio()
        let audioID = UUID()

        controller.toggle(first, id: audioID)
        controller.toggle(replacement, id: audioID)

        XCTAssertEqual(first.playCount, 1)
        XCTAssertEqual(first.pauseCount, 1)
        XCTAssertEqual(replacement.playCount, 0)
        XCTAssertFalse(controller.isPlaying(id: audioID))
    }

    func testTogglingPausedIdentifierResumesExistingAudioWithoutStartingReplacement() {
        let controller = AudioPlaybackController()
        let first = SpyPlayableAudio()
        let pausedReplacement = SpyPlayableAudio()
        let resumedReplacement = SpyPlayableAudio()
        let audioID = UUID()

        controller.toggle(first, id: audioID)
        controller.toggle(pausedReplacement, id: audioID)
        controller.toggle(resumedReplacement, id: audioID)

        XCTAssertEqual(first.playCount, 1)
        XCTAssertEqual(first.pauseCount, 1)
        XCTAssertEqual(first.resumeCount, 1)
        XCTAssertEqual(pausedReplacement.playCount, 0)
        XCTAssertEqual(resumedReplacement.playCount, 0)
        XCTAssertTrue(controller.isPlaying(id: audioID))
    }

    func testTogglingCurrentIdentifierDoesNotRequireReplacementAudio() {
        let controller = AudioPlaybackController()
        let audio = SpyPlayableAudio()
        let audioID = UUID()

        controller.toggle(audio, id: audioID)
        let paused = controller.toggleCurrent(id: audioID)
        let resumed = controller.toggleCurrent(id: audioID)

        XCTAssertEqual(paused, false)
        XCTAssertEqual(resumed, true)
        XCTAssertEqual(audio.playCount, 1)
        XCTAssertEqual(audio.pauseCount, 1)
        XCTAssertEqual(audio.resumeCount, 1)
    }

    func testRefreshingPlaybackStateClearsFinishedAudio() {
        let controller = AudioPlaybackController()
        let audio = SpyPlayableAudio()

        controller.toggle(audio)
        audio.isAudioPlaying = false
        controller.refreshPlaybackState()

        XCTAssertFalse(controller.isPlaying(audio))
    }

    func testPlayingFromProgressSeeksAudioBeforeStartingPlayback() {
        let controller = AudioPlaybackController()
        let audio = SpyPlayableAudio()

        controller.play(audio, id: "segment-1", startProgress: 0.25)

        XCTAssertEqual(audio.currentTime, 2.5, accuracy: 0.001)
        XCTAssertEqual(audio.playCount, 1)
        XCTAssertEqual(controller.progress(id: "segment-1"), 0.25, accuracy: 0.001)
    }

    func testPlayingFromProgressClampsProgressIntoDurationBounds() {
        let controller = AudioPlaybackController()
        let audio = SpyPlayableAudio()

        controller.play(audio, id: "segment-1", startProgress: 1.5)

        XCTAssertEqual(audio.currentTime, 10, accuracy: 0.001)
        XCTAssertEqual(controller.progress(id: "segment-1"), 1, accuracy: 0.001)
    }
}

private final class SpyPlayableAudio: PlayableAudio {
    var isAudioPlaying = false
    var duration: TimeInterval = 10
    var currentTime: TimeInterval = 0
    private(set) var playCount = 0
    private(set) var pauseCount = 0
    private(set) var resumeCount = 0
    private(set) var stopCount = 0

    func playAudio() {
        isAudioPlaying = true
        playCount += 1
    }

    func pauseAudio() {
        isAudioPlaying = false
        pauseCount += 1
    }

    func resumeAudio() {
        isAudioPlaying = true
        resumeCount += 1
    }

    func stopAudio() {
        isAudioPlaying = false
        stopCount += 1
    }
}
