import XCTest
@testable import TTScc

final class AppPathsTests: XCTestCase {
    func testBackendScriptPathExistsInCurrentCheckout() {
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: AppPaths.backendScript.path),
            "Expected backend script to exist at \(AppPaths.backendScript.path)"
        )
    }
}
