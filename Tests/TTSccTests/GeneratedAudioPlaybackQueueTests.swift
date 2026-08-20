import XCTest
@testable import TTScc

final class GeneratedAudioPlaybackQueueTests: XCTestCase {
    func testQueueReturnsPlayableIDsAfterStartIDInOrder() {
        var queue = GeneratedAudioPlaybackQueue()
        let first = UUID()
        let second = UUID()
        let third = UUID()

        queue.start(from: second, playableAudioIDs: [first, second, third])

        XCTAssertEqual(queue.nextAudioID(), third)
        XCTAssertNil(queue.nextAudioID())
    }

    func testStoppingQueueDiscardsRemainingAudioIDs() {
        var queue = GeneratedAudioPlaybackQueue()
        let first = UUID()
        let second = UUID()
        queue.start(from: first, playableAudioIDs: [first, second])
        queue.stop()

        XCTAssertNil(queue.nextAudioID())
    }
}
