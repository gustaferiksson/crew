import XCTest

private let title = "Brown sheepskin slippers"

final class PinnedCardUITests: XCTestCase {
    @MainActor func testTheNewestCardPinsAsAChipAboveTheComposerThatOpensTheSameSheetAsItsPreview() {
        let app = XCUIApplication()
        app.launchArguments = ["-snapshot", "chat-a2ui-pinned", "-server", "hermes.example.com", "-username", "gustaf"]
        app.launch()

        let button = app.buttons.matching(NSPredicate(format: "label == %@ AND value == %@", title, "Pinned card")).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 30), "the pinned card should be a chip:\n\(app.debugDescription)")
        XCTAssertFalse(app.navigationBars["Hermes"].buttons[title].exists, "the pin is no longer a navigation bar button")
        let attach = app.buttons["Attach"]
        XCTAssertTrue(button.frame.maxY <= attach.frame.minY && button.frame.maxY > attach.frame.minY - 40, "the chip sits just above the + button")
        XCTAssertEqual(button.frame.minX, attach.frame.minX, accuracy: 2, "the chip lines up with the + button")
        XCTAssertLessThan(button.frame.width, app.windows.firstMatch.frame.width * 0.8, "the chip hugs its content")
        let dismiss = app.buttons.matching(NSPredicate(format: "label == %@", "Unpin")).firstMatch
        XCTAssertTrue(dismiss.exists, "the chip has an X labelled Unpin")
        XCTAssertEqual(dismiss.frame.midY, button.frame.midY, accuracy: 2, "the X sits in the chip")
        XCTAssertGreaterThanOrEqual(dismiss.frame.minX, button.frame.maxX - 1, "the X trails the chip's title")

        button.tap()
        let sheet = app.navigationBars[title]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "the card sheet should open")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(sheet.exists, "the card sheet should stay open")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "pinned-card-sheet"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        let top = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 600)))
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "swiping down should close the sheet")
        XCTAssertTrue(button.exists, "closing the sheet keeps the pin")

        button.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        sheet.buttons["Keep Pinned"].tap()
        XCTAssertTrue(sheet.buttons["Unpin"].waitForExistence(timeout: 5), "a kept card offers Unpin")
        XCTAssertTrue(button.exists, "Keep Pinned leaves the chip")
        sheet.buttons["Unpin"].tap()
        XCTAssertTrue(sheet.buttons["Pin"].waitForExistence(timeout: 5), "Unpin in the sheet keeps it open")
        XCTAssertTrue(button.waitForNonExistence(timeout: 5), "Unpin in the sheet removes the chip at once")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertTrue(button.waitForNonExistence(timeout: 5), "the chip goes once its card is unpinned")

        let preview = app.scrollViews.buttons.matching(NSPredicate(format: "label == %@ AND value != %@", title, "Pinned card")).firstMatch
        XCTAssertTrue(preview.exists, "the transcript shows the card as a compact preview:\n\(app.debugDescription)")
        preview.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "the preview opens the same card sheet")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(sheet.exists, "the card sheet opened from the transcript should stay open")
        sheet.buttons["Pin"].tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Pin in the sheet brings the chip back")
        XCTAssertTrue(sheet.exists, "pinning keeps the sheet open")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))

        dismiss.tap()
        XCTAssertTrue(button.waitForNonExistence(timeout: 5), "the chip's X unpins it")

        preview.press(forDuration: 1.2)
        let pin = app.buttons["Pin Card"]
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "the preview's context menu should offer Pin Card")
        pin.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Pin Card brings the chip back")

        button.press(forDuration: 1.2)
        let unpins = app.buttons.matching(NSPredicate(format: "label == %@", "Unpin"))
        _ = unpins.element(boundBy: 1).waitForExistence(timeout: 5)
        let menuUnpin = unpins.allElementsBoundByIndex.max { $0.frame.width < $1.frame.width }
        XCTAssertGreaterThan(menuUnpin?.frame.width ?? 0, 100, "the chip's context menu offers Unpin")
        menuUnpin?.tap()
        XCTAssertTrue(button.waitForNonExistence(timeout: 5), "Unpin from the chip's context menu removes it")

        preview.press(forDuration: 1.2)
        XCTAssertTrue(pin.waitForExistence(timeout: 5))
        pin.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5))

        button.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let other = app.buttons.matching(NSPredicate(format: "label == %@", "More slippers")).firstMatch
        other.tap()
        let otherSheet = app.navigationBars["More slippers"]
        XCTAssertTrue(otherSheet.waitForExistence(timeout: 5), "tapping another preview under the medium sheet swaps to that card")

        otherSheet.buttons["Pin"].tap()
        let otherChip = app.buttons.matching(NSPredicate(format: "label == %@ AND value == %@", "More slippers", "Pinned card")).firstMatch
        XCTAssertTrue(otherChip.waitForExistence(timeout: 5), "a second card pins next to the first")
        XCTAssertTrue(button.exists, "pinning another card keeps the first one")
        XCTAssertGreaterThan(button.frame.minX, otherChip.frame.maxX, "the newest pin comes first")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(otherSheet.waitForNonExistence(timeout: 5))
        button.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "each chip opens its own card")
    }
}
