import XCTest

final class BuildFloUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false; app = XCUIApplication(); app.launchArguments = ["--demo"]; app.launch() }
    func testBrowseSearchAndReportIssue() {
        let row = app.buttons["asset.demo-excavator"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.tap()
        app.buttons["detail.issues"].tap()
        app.buttons["issues.add"].tap()
        let title = app.textFields["action.title"].exists ? app.textFields["action.title"] : app.textViews["action.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5)); title.tap(); title.typeText("Hydraulic leak")
        let meter = app.textFields["action.reading"]; meter.tap(); meter.typeText("248")
        app.buttons["action.submit"].tap()
        XCTAssertTrue(app.staticTexts["Hydraulic leak"].waitForExistence(timeout: 5))
    }
    func testFiltersAndCreateAsset() {
        app.buttons["Filters"].tap()
        let retired = app.switches["Retired"]; XCTAssertTrue(retired.waitForExistence(timeout: 5)); retired.switches.firstMatch.exists ? retired.switches.firstMatch.tap() : retired.tap(); XCTAssertEqual(retired.value as? String, "1"); app.buttons["Apply"].tap(); let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.navigationBars["Filters"]); XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
        XCTAssertTrue(app.buttons["asset.demo-retired"].waitForExistence(timeout: 5))
        app.buttons["Add asset"].tap()
        let field = app.textFields["editor.name"]; XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap(); field.typeText("Demo generator")
        app.buttons["editor.save"].tap()
        XCTAssertTrue(app.staticTexts["Demo generator"].waitForExistence(timeout: 5))
    }
    func testRequestAvailableAsset() {
        XCTAssertTrue(app.buttons["asset.demo-excavator"].waitForExistence(timeout: 15)); app.buttons["asset.demo-excavator"].tap()
        app.buttons["detail.requests"].tap(); app.buttons["requests.add"].tap()
        let field = app.textFields["action.title"].exists ? app.textFields["action.title"] : app.textViews["action.title"]
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap(); field.typeText("Foundation work")
        app.buttons["action.submit"].tap(); XCTAssertTrue(app.staticTexts["Foundation work"].waitForExistence(timeout: 5))
    }
}
