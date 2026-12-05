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

    @MainActor func testDraggingAPinnedRoomTileOntoAnotherSwapsTheirPlaces() {
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "sidebar-rooms", "-server", "hermes.example.com", "-username", "gustaf"]
        app.launch()

        let docsRow = app.staticTexts["Docs Review"]
        XCTAssertTrue(docsRow.waitForExistence(timeout: 10))
        docsRow.press(forDuration: 1.0)
        app.buttons["Pin"].tap()

        let launch = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Launch Crew")).firstMatch
        let docs = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Docs Review")).firstMatch
        XCTAssertTrue(docs.waitForExistence(timeout: 5))
        XCTAssertLessThan(launch.frame.minX.rounded(), docs.frame.minX.rounded(), "the newer room comes first before any reorder")

        docs.press(forDuration: 0.8, thenDragTo: launch)

        let swapped = NSPredicate { _, _ in docs.frame.minX.rounded() < launch.frame.minX.rounded() }
        wait(for: [expectation(for: swapped, evaluatedWith: nil)], timeout: 5)
        XCTAssertEqual(docs.frame.minY.rounded(), launch.frame.minY.rounded(), "both stay in the same grid row")
        XCTAssertFalse(app.navigationBars.buttons["Docs Review"].exists, "a drag does not open the chat")
    }

    @MainActor func testTappingAPinnedTileOpensItsChat() {
        let app = launch()

        let ada = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Ada Lovelace")).firstMatch
        XCTAssertTrue(ada.waitForExistence(timeout: 10))
        ada.tap()

        XCTAssertTrue(app.navigationBars.buttons["Ada Lovelace"].waitForExistence(timeout: 5), "the chat's navigation bar names the tapped bot")
    }
}
