import XCTest

final class StreamHubUITests: XCTestCase {
    @MainActor
    func testLaunchAndUpdatedPlatformCatalogue() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui-tests"]
        app.launch()
        XCTAssertTrue(app.buttons["add-platform"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["JioHotstar"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["YouTube"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["JioCinema"].exists)
        XCTAssertFalse(app.staticTexts["Disney+ Hotstar"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "StreamHub-home"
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
    @MainActor
    func testHomePaletteBrowserFallbackAndReturn() {
        let app = XCUIApplication()
        app.launchArguments = ["--offline-ui-tests"]
        app.launch()
        let search = app.buttons["home-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.click()
        let field = app.textFields["palette-search"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        field.typeText("Netflix")
        let netflix = app.buttons["palette-result-5A10D000-0000-4000-8000-000000000002"]
        XCTAssertTrue(netflix.waitForExistence(timeout: 5))
        netflix.click()
        XCTAssertTrue(app.buttons["browser-only-open"].waitForExistence(timeout: 5))
        app.typeKey("0", modifierFlags: .command)
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let recent = app.buttons["recent-platform-5A10D000-0000-4000-8000-000000000002"]
        XCTAssertTrue(recent.waitForExistence(timeout: 8), "Opening Netflix should record it in recent history")
        let clear = app.buttons["clear-recents"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "StreamHub-dashboard"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        clear.click()
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clear)
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 5), .completed)
        XCTAssertFalse(recent.exists)
    }
}
