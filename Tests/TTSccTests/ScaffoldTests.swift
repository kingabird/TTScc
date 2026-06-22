import XCTest
@testable import TTScc

final class ScaffoldTests: XCTestCase {
    func testTaskStoreCanBeCreated() {
        let store = TaskStore()

        XCTAssertNotNil(store)
    }
}
