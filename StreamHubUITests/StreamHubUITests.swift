import XCTest

final class StreamHubUITests: XCTestCase {
    @MainActor
    func testLaunchAndUpdatedPlatformCatalogue() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui-tests"]
        app.launch()
        XCTAssertTrue(app.buttons["add-platform"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["JioHotstar"].exists)
        XCTAssertTrue(app.staticTexts["YouTube"].exists)
        XCTAssertFalse(app.staticTexts["JioCinema"].exists)
        XCTAssertFalse(app.staticTexts["Disney+ Hotstar"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "StreamHub-v1.2-launch"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testCustomPlatformFormRejectsHTTPAndAcceptsHTTPS() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui-tests"]
        app.launch()
        let add = app.buttons["add-platform"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.click()
        let name = app.textFields["platform-name"]
        let url = app.textFields["platform-url"]
        let save = app.buttons["save-platform"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)

        name.click()
        name.typeText("CI Example")
        url.click()
        url.typeText("http://example.com")
        XCTAssertFalse(save.isEnabled)

        url.typeKey("a", modifierFlags: .command)
        url.typeText("https://example.com")
        XCTAssertTrue(save.isEnabled)
        app.buttons["cancel-platform"].click()
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertFalse(name.exists)
    }
}
