import XCTest
@testable import TTScc

final class JobEventTests: XCTestCase {
    func testDecodesSegmentCompletedEvent() throws {
        let data = #"{"type":"segment_completed","index":1,"total":3,"audio":"/tmp/segment-0001.wav"}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(JobEvent.self, from: data)
        XCTAssertEqual(event.type, "segment_completed")
        XCTAssertEqual(event.index, 1)
        XCTAssertEqual(event.total, 3)
        XCTAssertEqual(event.audio, "/tmp/segment-0001.wav")
    }
}
