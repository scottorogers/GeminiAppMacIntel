import XCTest

final class GeminiIntelUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func makeApp(arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--skip-startup-tasks"] + arguments
        return app
    }

    func testMainWindowAndLocalChecks() {
        let app = makeApp(arguments: ["--uitest-open-app"])
        app.launch()
        XCTAssertTrue(app.windows["Gemini"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Open in Browser"].waitForExistence(timeout: 5))
        app.menuBars.menuBarItems["GeminiIntel"].click()
        app.menuItems["Local Media and Download Check"].click()
        XCTAssertTrue(app.links["Save test file"].waitForExistence(timeout: 10))
    }

    func testMiniChatLaunches() {
        let app = makeApp(arguments: ["--uitest-open-minichat"])
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["window.minichat"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Open in Browser"].waitForExistence(timeout: 5))
    }
}
