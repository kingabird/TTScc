import XCTest
@testable import TTScc

final class AppPathsTests: XCTestCase {
    func testBackendScriptPathExistsInCurrentCheckout() {
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: AppPaths.backendScript.path),
            "Expected backend script to exist at \(AppPaths.backendScript.path)"
        )
    }

    func testBackendAdapterScriptPathExistsBesideBackendScript() {
        XCTAssertEqual(
            AppPaths.backendAdapterScript.deletingLastPathComponent(),
            AppPaths.backendScript.deletingLastPathComponent()
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: AppPaths.backendAdapterScript.path))
    }
}
