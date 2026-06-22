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

    func testDecodesNumericFieldsFromStrings() throws {
        let data = #"{"type":"segment_completed","index":"1","total":"3"}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(JobEvent.self, from: data)
        XCTAssertEqual(event.index, 1)
        XCTAssertEqual(event.total, 3)
    }

    func testNonnumericStringFieldsDecodeAsNil() throws {
        let data = #"{"type":"segment_completed","index":"first","total":"many"}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(JobEvent.self, from: data)
        XCTAssertNil(event.index)
        XCTAssertNil(event.total)
    }

    func testDecodesWithUnknownExtraFields() throws {
        let data = #"{"type":"progress","message":"Working","unexpected":{"nested":true}}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(JobEvent.self, from: data)
        XCTAssertEqual(event.type, "progress")
        XCTAssertEqual(event.message, "Working")
    }

    func testDecodesWithMissingOptionalFields() throws {
        let data = #"{"type":"completed"}"#.data(using: .utf8)!
        let event = try JSONDecoder().decode(JobEvent.self, from: data)
        XCTAssertEqual(event.type, "completed")
        XCTAssertNil(event.message)
        XCTAssertNil(event.index)
        XCTAssertNil(event.total)
        XCTAssertNil(event.audio)
        XCTAssertNil(event.output)
    }
}
