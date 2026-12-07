import XCTest

final class BuildFloUITests: XCTestCase {
    var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false; app = XCUIApplication(); app.launchArguments = ["--demo"]; app.launch() }
    func testFleetReviewAndWorkOrderEntry() {
        app.tabBars.buttons["Fleet"].tap()
        app.buttons["Asset review"].tap()
        XCTAssertTrue(app.buttons["Columns"].waitForExistence(timeout: 5))
        app.buttons["Columns"].tap()
        XCTAssertTrue(app.switches["License plate"].exists)
        app.buttons["Done"].tap()
        app.buttons["Select CAT 320 Excavator"].tap()
        app.buttons["Edit 1"].tap()
        XCTAssertTrue(app.switches["Change category"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        app.navigationBars.buttons["Fleet"].tap()
        app.buttons["Work orders"].tap()
        app.buttons["New work order"].tap()
        app.buttons["Choose an asset"].tap()
        app.buttons.containing(.staticText, identifier: "CAT 320 Excavator").firstMatch.tap()
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Work order for EQ-014"].waitForExistence(timeout: 10))
        app.buttons["Work order for EQ-014"].tap()
        XCTAssertTrue(app.buttons["Create issue on order"].waitForExistence(timeout: 5))
    }
    func testExistingOrderEditorTabPreservesUnsavedChanges() {
        app.tabBars.buttons["Fleet"].tap()
        app.buttons["Work orders"].tap()
        app.buttons["New work order"].tap()
        app.buttons["Choose an asset"].tap()
        app.buttons["picker.asset.demo-excavator"].tap()
        app.buttons["Save"].tap()
        let order = app.buttons["Work order for EQ-014"]
        XCTAssertTrue(order.waitForExistence(timeout: 8))
        order.tap()
        app.navigationBars.buttons["Edit"].tap()
        let transfer = app.buttons["Open in editor tab"]
        XCTAssertTrue(transfer.waitForExistence(timeout: 5))
        transfer.tap()
        let editor = app.tabBars.buttons["Editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let schedule = app.switches["Schedule work"]
        schedule.tap()
        app.tabBars.buttons["Fleet"].tap()
        editor.tap()
        XCTAssertEqual(schedule.value as? String, "1")
        app.buttons["Save"].tap()
        XCTAssertFalse(editor.waitForExistence(timeout: 2))
        XCTAssertTrue(app.navigationBars.buttons["Edit"].exists)
    }
    func testBundleFieldIssuesIntoOneOrder() {
        app.tabBars.buttons["Fleet"].tap()
        app.buttons["Issues"].tap()
        let hood = app.buttons["Select Hood won’t latch"]
        XCTAssertTrue(hood.waitForExistence(timeout: 8))
        hood.tap()
        app.buttons["Select Inspect release cable"].tap()
        app.buttons["Add to work order (2)"].tap()
        app.buttons["Create new work order"].tap()
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Add to work order (0)"].waitForExistence(timeout: 8))
        app.navigationBars.buttons["Fleet"].tap()
        app.buttons["Work orders"].tap()
        let order = app.buttons["Work order for VH-008"]
        XCTAssertTrue(order.waitForExistence(timeout: 8))
        order.tap()
        app.swipeUp()
        let cable = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Inspect release cable")).firstMatch
        XCTAssertTrue(cable.waitForExistence(timeout: 8), app.debugDescription)
    }
    func testApplyRecurringServiceItem() {
        let truck = app.buttons["asset.demo-truck"]
        if !truck.exists && app.buttons["Choose an asset"].waitForExistence(timeout: 2) {
            app.buttons["Choose an asset"].tap()
            app.buttons["picker.asset.demo-truck"].tap()
        } else {
            if !truck.isHittable { app.swipeUp() }
            XCTAssertTrue(truck.waitForExistence(timeout: 8))
            truck.tap()
        }
        app.buttons["Maintenance schedules"].tap()
        let oil = app.switches["service.item.demo-oil"]
        XCTAssertTrue(oil.waitForExistence(timeout: 8))
        if oil.switches.firstMatch.exists { oil.switches.firstMatch.tap() } else { oil.tap() }
        app.buttons["Add selected items (1)"].tap()
        let open = app.buttons["Open work order"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        XCTAssertTrue(app.staticTexts["Monthly truck inspection"].waitForExistence(timeout: 8))
    }
    func testAssetQuickActions() throws {
        let asset = app.buttons["asset.demo-excavator"]
        XCTAssertTrue(asset.waitForExistence(timeout: 15))
        asset.tap()
        for (button, form) in [("Report issue", "Report an issue"), ("New work order", "New work order"),
                               ("Log reading", "Add meter reading"), ("Request asset", "Request asset")] {
            let action = app.buttons[button]
            XCTAssertTrue(action.waitForExistence(timeout: 8))
            action.tap()
            XCTAssertTrue(app.navigationBars[form].waitForExistence(timeout: 8))
            let name = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "CAT 320 Excavator")).firstMatch
            XCTAssertTrue(name.exists)
            app.buttons["Cancel"].tap()
        }
    }

    func testWorkOrderFromSingleIssue() {
        app.tabBars.buttons["Fleet"].tap()
        app.buttons["Issues"].tap()
        let issue = app.buttons["Hood won’t latch"]
        XCTAssertTrue(issue.waitForExistence(timeout: 10))
        issue.tap()
        app.buttons["Add to work order"].tap()
        XCTAssertTrue(app.staticTexts["Hood won’t latch"].waitForExistence(timeout: 5))
        app.buttons["Create new work order"].tap()
        XCTAssertTrue(app.navigationBars["New work order"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssertTrue(app.navigationBars["Issue"].waitForExistence(timeout: 8))
    }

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
        XCTAssertTrue(app.buttons["Hydraulic leak"].waitForExistence(timeout: 5))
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
    func testAdminApprovesAssetRequest() {
        let laser = app.buttons["asset.demo-laser"]
        XCTAssertTrue(laser.waitForExistence(timeout: 10))
        laser.tap()
        let requests = app.buttons["detail.requests"]
        XCTAssertTrue(requests.waitForExistence(timeout: 5))
        XCTAssertTrue(requests.label.contains("1 pending"))
        requests.tap()

        let approve = app.buttons["requests.approve.demo-layout-request"]
        XCTAssertTrue(approve.waitForExistence(timeout: 5))
        approve.tap()
        app.alerts.buttons["Cancel"].tap()
        approve.tap()
        app.alerts.buttons["Approve"].tap()
        XCTAssertTrue(app.staticTexts["Approved"].waitForExistence(timeout: 8))
        XCTAssertFalse(approve.exists)
        XCTAssertFalse(app.buttons["requests.add"].isEnabled)

        app.navigationBars.buttons["Asset details"].tap()
        XCTAssertTrue(requests.waitForExistence(timeout: 5))
        XCTAssertTrue(requests.label.contains("0 pending"))
        XCTAssertTrue(app.staticTexts["In Use"].exists)
    }

    func testRequestAvailableAsset() {
        XCTAssertTrue(app.buttons["asset.demo-excavator"].waitForExistence(timeout: 15)); app.buttons["asset.demo-excavator"].tap()
        let counter = app.buttons["detail.requests"]
        func expectCount(_ count: Int) {
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "\(count) pending"), object: counter)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 8), .completed, counter.label)
        }
        expectCount(0)
        app.buttons["Request asset"].tap()
        let quickPurpose = app.textFields["action.title"].exists ? app.textFields["action.title"] : app.textViews["action.title"]
        quickPurpose.tap()
        quickPurpose.typeText("Morning delivery")
        app.buttons["action.submit"].tap()
        expectCount(1)
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.buttons["action.submit"])
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: counter)
        XCTAssertEqual(XCTWaiter.wait(for: [visible], timeout: 5), .completed)
        counter.tap()
        let add = app.buttons["requests.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.tap()
        let field = app.textFields["action.title"].exists ? app.textFields["action.title"] : app.textViews["action.title"]
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap(); field.typeText("Foundation work")
        app.buttons["action.submit"].tap(); XCTAssertTrue(app.staticTexts["Foundation work"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Asset details"].tap()
        expectCount(2)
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
