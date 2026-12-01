import XCTest

/// Smoke tests for the root flow and the 5-position navigation (spec §4).
final class NavigationUITests: XCTestCase {
    /// `-key value` launch arguments populate UserDefaults' argument domain.
    private let skipOnboarding = ["-onboarding.completed", "YES"]

    override func setUp() {
        continueAfterFailure = false
    }

    func testOnboardingSkipLeadsToApp() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboarding.completed", "NO"]
        app.launch()
        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()
        // Debug build is pre-signed-in with sample data → main tabs.
        XCTAssertTrue(app.buttons["tab.home"].waitForExistence(timeout: 5))
    }

    func testTabsAndCreateSheet() {
        let app = XCUIApplication()
        app.launchArguments = skipOnboarding
        app.launch()

        let memories = app.buttons["tab.memories"]
        XCTAssertTrue(memories.waitForExistence(timeout: 5))
        memories.tap()
        XCTAssertTrue(memories.isSelected)

        app.buttons["tab.create"].tap()
        let close = app.buttons["create.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        close.tap()

        XCTAssertTrue(memories.isSelected, "Closing the create sheet must keep the previous tab")

        for id in ["tab.us", "tab.profile", "tab.home"] {
            let tab = app.buttons[id]
            tab.tap()
            XCTAssertTrue(tab.isSelected)
        }
    }

    func testSoloStateShowsInviteCTA() {
        let app = XCUIApplication()
        app.launchArguments = skipOnboarding + ["-uiTestingSolo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["home.invite.title"].waitForExistence(timeout: 5))
    }
}
