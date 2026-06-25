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
}

private final class SpyPlayableAudio: PlayableAudio {
    private(set) var playCount = 0
    private(set) var stopCount = 0

    func playAudio() {
        playCount += 1
    }

    func stopAudio() {
        stopCount += 1
    }
}
