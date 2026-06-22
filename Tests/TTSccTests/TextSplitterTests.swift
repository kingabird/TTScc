import XCTest
@testable import TTScc

final class TextSplitterTests: XCTestCase {
    func testDefaultRangeSplitsLongTextAtOneHundredCharacters() throws {
        let text = String(repeating: "甲", count: 101)
        let chunks = try TextSplitter.split(text, minCharacters: 1, maxCharacters: 100)
        XCTAssertEqual(chunks.map(\.text.count), [100, 1])
    }

    func testMergesSmallTailWhenItFits() throws {
        let chunks = try TextSplitter.split("第一句。第二句。", minCharacters: 5, maxCharacters: 20)
        XCTAssertEqual(chunks.map(\.text), ["第一句。第二句。"])
    }

    func testRejectsInvalidRange() {
        XCTAssertThrowsError(try TextSplitter.split("abc", minCharacters: 10, maxCharacters: 5))
    }
}
