import XCTest
@testable import TTScc

final class TextStatisticsTests: XCTestCase {
    func testEmptyTextHasZeroCharactersAndSentences() {
        let statistics = TextStatistics(text: " \n ")

        XCTAssertEqual(statistics.characterCount, 0)
        XCTAssertEqual(statistics.sentenceCount, 0)
    }

    func testCountsTrimmedCharactersAndSentenceDelimiters() {
        let statistics = TextStatistics(text: "第一句。第二句！\nThird?")

        XCTAssertEqual(statistics.characterCount, 15)
        XCTAssertEqual(statistics.sentenceCount, 3)
    }

    func testTextWithoutDelimitersCountsAsOneSentenceWhenNonEmpty() {
        let statistics = TextStatistics(text: "没有句号的一段文本")

        XCTAssertEqual(statistics.characterCount, 9)
        XCTAssertEqual(statistics.sentenceCount, 1)
    }

    func testCountsTrailingSentenceWithoutDelimiter() {
        let statistics = TextStatistics(text: "第一句。第二句")

        XCTAssertEqual(statistics.sentenceCount, 2)
    }
}
