import XCTest

/// Smoke test for the 5-position navigation (spec §4): "+" opens a sheet and keeps the current tab.
final class NavigationUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTabsAndCreateSheet() {
        let app = XCUIApplication()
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
        app.launchArguments = ["-uiTestingSolo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["home.invite.title"].waitForExistence(timeout: 5))
    }
}
