import XCTest

final class PinnedTileMenuUITests: XCTestCase {
    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "sidebar", "-server", "hermes.example.com", "-username", "gustaf"]
        app.launch()
        return app
    }

    @MainActor func testLongPressingAPinnedTileOpensThatBotsMenu() {
        let app = launch()

        let hermes = app.buttons["Hermes"]
        XCTAssertTrue(hermes.waitForExistence(timeout: 10))
        hermes.press(forDuration: 1.0)

        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Delete…"].exists, "Hermes is the default bot and has no Delete; the first pinned tile (Scout) does")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "pinned-tile-menu"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertFalse(app.navigationBars.buttons["Hermes"].exists, "a long-press does not open the chat")
    }

    @MainActor func testTappingAPinnedTileOpensItsChat() {
        let app = launch()

        let ada = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Ada Lovelace")).firstMatch
        XCTAssertTrue(ada.waitForExistence(timeout: 10))
        ada.tap()

        XCTAssertTrue(app.navigationBars.buttons["Ada Lovelace"].waitForExistence(timeout: 5), "the chat's navigation bar names the tapped bot")
    }
}
