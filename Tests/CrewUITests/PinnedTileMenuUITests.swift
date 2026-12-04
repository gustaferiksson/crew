import XCTest

final class PinnedTileMenuUITests: XCTestCase {
    @MainActor func testLongPressingAPinnedTileOpensThatBotsMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "sidebar", "-server", "hermes.example.com", "-username", "gustaf"]
        app.launch()

        let hermes = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Hermes")).firstMatch
        XCTAssertTrue(hermes.waitForExistence(timeout: 10))
        hermes.press(forDuration: 1.0)

        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Delete…"].exists, "Hermes is the default bot and has no Delete; the first pinned tile (Scout) does")
    }
}
