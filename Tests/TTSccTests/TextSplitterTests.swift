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

    func testNormalizesLineBreaksRemovesEmptyLinesAndConcatenatesLines() throws {
        let chunks = try TextSplitter.split("  第一行。\r\n\r第二行。\n\n  第三行。  ", maxCharacters: 50)
        XCTAssertEqual(chunks.map(\.text), ["第一行。第二行。第三行。"])
    }

    func testCollapsesIntraLineAsciiWhitespaceRunsToSingleSpace() throws {
        let chunks = try TextSplitter.split("甲  \t乙\u{000C}\u{000B}丙。", maxCharacters: 50)
        XCTAssertEqual(chunks.map(\.text), ["甲 乙 丙。"])
    }

    func testSoftDelimitersSplitOverlongSentenceUnits() throws {
        let chunks = try TextSplitter.split("甲甲甲，乙乙乙，丙丙丙", maxCharacters: 4)
        XCTAssertEqual(chunks.map(\.text), ["甲甲甲，", "乙乙乙，", "丙丙丙"])
    }

    func testEmptyInputReturnsNoSegments() throws {
        let chunks = try TextSplitter.split(" \n\t\r\n ")
        XCTAssertEqual(chunks, [])
    }

    func testRejectsZeroMinimumCharacters() {
        XCTAssertThrowsError(try TextSplitter.split("abc", minCharacters: 0, maxCharacters: 5))
    }

    func testDoesNotMergeSmallTailWhenMergedChunkWouldExceedMax() throws {
        let text = String(repeating: "甲", count: 10) + "乙"
        let chunks = try TextSplitter.split(text, minCharacters: 5, maxCharacters: 10)
        XCTAssertEqual(chunks.map(\.text.count), [10, 1])
    }

    func testRejectsInvalidRange() {
        XCTAssertThrowsError(try TextSplitter.split("abc", minCharacters: 10, maxCharacters: 5))
    }
}
