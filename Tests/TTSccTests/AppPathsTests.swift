import XCTest
@testable import TTScc

final class AppPathsTests: XCTestCase {
    func testBackendScriptsAreLoadedFromResourceBundle() {
        let script = AppPaths.resolveBackendScript(environment: [:])
        XCTAssertTrue(script.path.contains(".bundle/"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: script.path))
        XCTAssertTrue(FileManager.default.fileExists(
            atPath: script.deletingLastPathComponent().appendingPathComponent("ttscc_indextts_adapter.py").path
        ))
    }

    func testExplicitBackendOverrideIsPreserved() {
        let script = AppPaths.resolveBackendScript(environment: ["TTSCC_BACKEND_SCRIPT": "/tmp/custom backend.py"])
        XCTAssertEqual(script.path, "/tmp/custom backend.py")
        XCTAssertEqual(AppPaths.resolveBackendScript(environment: ["TTSCC_BACKEND_SCRIPT": ""]),
                       AppPaths.resolveBackendScript(environment: [:]))
    }
}
