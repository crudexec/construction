import XCTest

final class BuildFloUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false; app = XCUIApplication(); app.launchArguments = ["--demo"]; app.launch() }
    func testBrowseSearchAndReportIssue() {
        let row = app.buttons["asset.demo-excavator"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.tap()
        XCTAssertTrue(app.buttons["detail.issues"].waitForExistence(timeout: 15))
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
    func testVendorContactsAndComments() {
        app.tabBars.buttons["Vendors"].tap()
        let row = app.buttons["vendor.demo-vendor-north"]; XCTAssertTrue(row.waitForExistence(timeout: 15)); row.tap()
        app.buttons["vendor.contacts"].tap(); app.buttons["Add contact"].tap()
        let first = app.textFields["contact.firstName"]; XCTAssertTrue(first.waitForExistence(timeout: 5)); first.tap(); first.typeText("Casey")
        let last = app.textFields["contact.lastName"]; last.tap(); last.typeText("Lane"); app.buttons["contact.save"].tap()
        XCTAssertTrue(app.staticTexts["Casey Lane"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["vendor.comments"].tap(); app.buttons["Add comment"].tap()
        let message = app.textViews["vendorComment.content"].exists ? app.textViews["vendorComment.content"] : app.textFields["vendorComment.content"]
        XCTAssertTrue(message.waitForExistence(timeout: 5)); message.tap(); message.typeText("Site visit confirmed")
        app.buttons["vendorComment.post"].tap(); XCTAssertTrue(app.staticTexts["Site visit confirmed"].waitForExistence(timeout: 5))
    }
    func testCreateVendor() {
        app.tabBars.buttons["Vendors"].tap(); app.buttons["Add vendor"].tap()
        let company = app.textFields["vendorEditor.company"]; XCTAssertTrue(company.waitForExistence(timeout: 5)); company.tap(); company.typeText("Native Supply")
        let name = app.textFields["vendorEditor.name"]; name.tap(); name.typeText("Alex Morgan")
        app.buttons["vendorEditor.save"].tap(); XCTAssertTrue(app.staticTexts["Native Supply"].waitForExistence(timeout: 5))
    }

    func testCreateProjectAndMilestone() {
        app.tabBars.buttons["Projects"].tap(); app.buttons["Add project"].tap()
        let title = app.textFields["projectEditor.title"]; XCTAssertTrue(title.waitForExistence(timeout: 5)); title.tap(); title.typeText("Native field project")
        app.buttons["projectEditor.save"].tap()
        XCTAssertTrue(app.buttons["project.milestones"].waitForExistence(timeout: 10)); app.buttons["project.milestones"].tap()
        app.buttons["Add milestone"].tap()
        let milestone = app.textFields["milestoneEditor.title"]; XCTAssertTrue(milestone.waitForExistence(timeout: 5)); milestone.tap(); milestone.typeText("Ready for handover")
        app.buttons["milestoneEditor.save"].tap(); XCTAssertTrue(app.staticTexts["Ready for handover"].waitForExistence(timeout: 5))
    }
    func testProjectTaskAndComment() {
        app.tabBars.buttons["Projects"].tap()
        let row = app.buttons["project.demo-project-riverside"]; XCTAssertTrue(row.waitForExistence(timeout: 15)); row.tap()
        XCTAssertTrue(app.buttons["project.tasks"].waitForExistence(timeout: 10)); app.buttons["project.tasks"].tap(); app.buttons["Add task"].tap()
        let title = app.textFields["taskEditor.title"]; XCTAssertTrue(title.waitForExistence(timeout: 5)); title.tap(); title.typeText("Inspect scaffold")
        capture("project-task-editor")
        app.buttons["taskEditor.save"].tap()
        let task = app.staticTexts["Inspect scaffold"]; XCTAssertTrue(task.waitForExistence(timeout: 5)); task.tap()
        XCTAssertTrue(app.buttons["task.addComment"].waitForExistence(timeout: 5)); app.buttons["task.addComment"].tap()
        let comment = app.textViews["taskComment.content"]; XCTAssertTrue(comment.waitForExistence(timeout: 5)); comment.tap(); comment.typeText("Inspection booked for Monday")
        app.buttons["taskComment.post"].tap(); XCTAssertTrue(app.staticTexts["Inspection booked for Monday"].waitForExistence(timeout: 5))
        app.buttons["task.complete"].tap(); XCTAssertTrue(app.buttons["Reopen task"].waitForExistence(timeout: 5))
        capture("project-task-completed")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testGanttNavigationAndDetails() {
        app.tabBars.buttons["Projects"].tap()
        let project = app.buttons["project.demo-project-riverside"]; XCTAssertTrue(project.waitForExistence(timeout: 15)); project.tap()
        app.buttons["project.gantt"].tap()
        let activity = app.buttons["gantt.row.activity-demo-schedule-foundation"]
        XCTAssertTrue(activity.waitForExistence(timeout: 10))
        capture("gantt-phone")
        activity.tap(); XCTAssertTrue(app.staticTexts["Critical activity"].waitForExistence(timeout: 5)); app.buttons["Done"].tap()
        app.segmentedControls.buttons["Months"].tap()
        let before = app.staticTexts["gantt.range"].label
        app.buttons["Next period"].tap(); XCTAssertNotEqual(app.staticTexts["gantt.range"].label, before)
        app.buttons["gantt.today"].tap(); app.segmentedControls.buttons["Weeks"].tap()
        capture("gantt-today")
        let undated = app.buttons["gantt.unscheduled.task-demo-task-permit"]
        for _ in 0..<8 { if undated.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(undated.isHittable); undated.tap(); app.buttons["Open task"].tap()
        XCTAssertTrue(app.buttons["task.complete"].waitForExistence(timeout: 5))
    }

}
