import XCTest
@testable import Reference_Translator_litao

final class RTIntentTests: XCTestCase {
    func testTextIntentPostsTranslationDeepLink() async throws {
        let rtExpectation = expectation(forNotification: .rtOpenDeepLink, object: nil)
        _ = try await RTTextIntent().perform()
        await fulfillment(of: [rtExpectation], timeout: 5)
    }

    func testAppShortcutsExposeFourTranslationIntents() {
        XCTAssertEqual(RTAppShortcuts.appShortcuts.count, 4)
    }

    func testCameraIntentPostsCameraDeepLink() async throws {
        let rtExpectation = expectation(forNotification: .rtOpenDeepLink, object: nil)
        _ = try await RTCameraIntent().perform()
        await fulfillment(of: [rtExpectation], timeout: 5)
    }
}
