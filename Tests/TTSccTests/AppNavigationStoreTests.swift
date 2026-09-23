import XCTest
@testable import TTScc

final class AppNavigationStoreTests: XCTestCase {
    func testMenuRequestsOpenWorkspaceWithPendingNavigationAlreadyAvailable() {
        let requests: [AppNavigationRequest] = [.newProject, .openProjects, .backendSettings, .openProject(UUID())]
        for request in requests {
            let navigation = AppNavigationStore()
            var opens = 0
            XCTAssertNil(navigation.request(after: 0))

            navigation.show(request) {
                opens += 1
                XCTAssertEqual(navigation.request(after: 0), request)
            }

            XCTAssertEqual(opens, 1)
            XCTAssertEqual(navigation.request(after: 0), request,
                           "A newly mounted workspace must still receive the menu request.")
            XCTAssertNil(navigation.request(after: navigation.requestCounter))
        }
    }

    func testRepeatedNewCommandsEachReopenWorkspaceAndDeliverOnce() {
        let navigation = AppNavigationStore()
        var opens = 0
        navigation.show(.newProject) { opens += 1 }
        let handled = navigation.requestCounter
        XCTAssertNil(navigation.request(after: handled))

        navigation.show(.newProject) { opens += 1 }

        XCTAssertEqual(opens, 2)
        XCTAssertEqual(navigation.request(after: handled), .newProject)
        XCTAssertNil(navigation.request(after: navigation.requestCounter))
    }

    func testLauncherCompletionReplacesEntryRequestAndOpensWorkspace() {
        let navigation = AppNavigationStore()
        navigation.show(.newProject) {}
        let handled = navigation.requestCounter
        var opened = false

        navigation.didOpenProjectFromLauncher {
            opened = true
            XCTAssertEqual(navigation.request(after: handled), .projectOpenedFromLauncher)
        }

        XCTAssertTrue(opened)
        XCTAssertEqual(navigation.request(after: 0), .projectOpenedFromLauncher)
    }
}
