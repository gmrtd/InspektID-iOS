import XCTest

#if targetEnvironment(simulator)
final class SampleDocumentUITests: XCTestCase {
    @MainActor
    func testSampleShowsFailedVerificationAndReopensFromHistory() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let history = app.navigationBars.buttons["Scan History"]
        history.tap()
        let cells = app.tables.cells
        let previousNewest = cells.firstMatch.exists ? cells.firstMatch.identifier : nil
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["Try Sample Document"].tap()
        let banner = app.staticTexts["Sample Document — Not a Real Identity"]
        let verdict = app.staticTexts["Verification Failed"]
        XCTAssertTrue(banner.waitForExistence(timeout: 10))
        XCTAssertTrue(verdict.waitForExistence(timeout: 10))
        app.segmentedControls.buttons["Technical"].tap()
        XCTAssertTrue(app.staticTexts["Data Trusted"].waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        history.tap()
        let newest = cells.firstMatch
        XCTAssertTrue(newest.waitForExistence(timeout: 5))
        let sampleID = newest.identifier
        XCTAssertNotNil(UUID(uuidString: sampleID))
        XCTAssertNotEqual(sampleID, previousNewest)
        cells[sampleID].tap()
        XCTAssertTrue(banner.waitForExistence(timeout: 10))
        XCTAssertTrue(verdict.waitForExistence(timeout: 10))

        // Clean up only the sample created by this test.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        cells[sampleID].swipeLeft()
        app.buttons["Delete"].tap()
        app.terminate()
        app.launch()
        history.tap()
        XCTAssertFalse(cells[sampleID].exists)
    }
}
#endif
