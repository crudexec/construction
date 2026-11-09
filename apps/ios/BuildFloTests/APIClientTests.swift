import XCTest
@testable import BuildFlo

final class StubProtocol: URLProtocol {
    static var respond: ((URLRequest) throws -> (Int, Data))!
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do { let (status, data) = try Self.respond(request); client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed); client?.urlProtocol(self, didLoad: data); client?.urlProtocolDidFinishLoading(self) } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() { }
}
@MainActor final class APIClientTests: XCTestCase {
    func client() -> APIClient { let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [StubProtocol.self]; return APIClient(baseURL: URL(string: "https://buildflo.example.test")!, session: URLSession(configuration: config)) }
    func testPaginationQueryAndBearerAuthentication() async throws {
        let api = client(); api.token = "test-token"
        StubProtocol.respond = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertEqual(query.first { $0.name == "search" }?.value, "Drill & saw")
            XCTAssertEqual(query.first { $0.name == "page" }?.value, "2")
            return (200, Data(#"{"data":[{"id":"asset-1","name":"Drill","type":"TOOL","status":"AVAILABLE"}],"pagination":{"page":2,"pageSize":25,"total":26,"totalPages":2}}"#.utf8))
        }
        let page: AssetPage = try await api.request("api/assets", query: [.init(name: "page", value: "2"), .init(name: "search", value: "Drill & saw")])
        XCTAssertEqual(page.data.first?.name, "Drill"); XCTAssertNil(page.data.first?.attachments)
    }
    func testExpiredSessionClearsAuthenticationButInvalidLoginDoesNot() async throws {
        let api = client(); var expired = 0; api.expired = { expired += 1 }
        StubProtocol.respond = { _ in (401, Data(#"{"error":"Invalid credentials"}"#.utf8)) }
        do { let _: LoginResponse = try await api.request("api/auth/login", method: "POST"); XCTFail("Expected rejection") } catch { XCTAssertEqual(expired, 0) }
        api.token = "expired"
        do { let _: AssetPage = try await api.request("api/assets"); XCTFail("Expected rejection") } catch { XCTAssertEqual(expired, 1) }
    }
    func testServerValidationMessageAndFileOriginProtection() async throws {
        let api = client(); StubProtocol.respond = { _ in (400, Data(#"{"error":"Equipment ID is already in use"}"#.utf8)) }
        do { let _: Asset = try await api.request("api/assets", method: "POST"); XCTFail("Expected rejection") } catch { XCTAssertEqual(error.localizedDescription, "Equipment ID is already in use") }
        let bad = Attachment(id: "1", category: "DOCUMENT", fileName: "file.pdf", fileSize: 10, mimeType: "application/pdf", url: "https://external.example.test/file.pdf")
        XCTAssertThrowsError(try api.attachmentURL(bad))
    }
    func testMultipartUploadAndOversizedFile() async throws {
        let api = client(); api.token = "test-token"; var calls = 0
        StubProtocol.respond = { request in calls += 1; XCTAssertEqual(request.httpMethod, "POST"); XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")!.contains("multipart/form-data; boundary=")); XCTAssertEqual(request.url?.path, "/api/assets/a1/attachments"); return (201, Data(#"{"id":"attachment"}"#.utf8)) }
        try await api.upload(assetId: "a1", data: Data("manual".utf8), name: "manual.txt", mime: "text/plain", category: "DOCUMENT")
        do { try await api.upload(assetId: "a1", data: Data(repeating: 0, count: 10 * 1024 * 1024 + 1), name: "large.txt", mime: "text/plain", category: "DOCUMENT"); XCTFail("Expected size rejection") } catch { XCTAssertTrue(error.localizedDescription.contains("10 MB")) }
        XCTAssertEqual(calls, 1)
    }
    func testDemoMutationsStayInMemoryAndFiltersHideRetiredAssets() async throws {
        let api = client(); api.demo = DemoTransport()
        StubProtocol.respond = { _ in XCTFail("Demo must never contact the network"); return (500, Data()) }
        let page: AssetPage = try await api.request("api/assets", query: AssetFilters().query)
        XCTAssertEqual(page.data.count, 5); XCTAssertFalse(page.data.contains { $0.status == "RETIRED" })
        let created: CreatedRecord = try await api.request("api/assets/demo-excavator/issues", method: "POST", body: ["title": "Hydraulic leak", "status": "OPEN", "urgency": "HIGH"])
        let issues: [Issue] = try await api.request("api/assets/demo-excavator/issues")
        XCTAssertEqual(issues.first?.id, created.id)
    }
    func testProductionLoginURLAndResponseContract() async throws {
        XCTAssertEqual(APIClient.productionURL.absoluteString, "https://buildfloapp.com")
        let api = client()
        StubProtocol.respond = { request in
            XCTAssertEqual(request.url?.path, "/api/auth/login"); XCTAssertEqual(request.httpMethod, "POST")
            return (200, Data(#"{"token":"signed-token","user":{"id":"u","email":"user@example.test","firstName":"Alex","lastName":"Morgan","role":"STAFF","company":{"id":"c","name":"Test company","currency":null,"status":"ACTIVE"}}}"#.utf8))
        }
        let login: LoginResponse = try await api.request("api/auth/login", method: "POST", body: ["email": "user@example.test", "password": "synthetic"])
        XCTAssertEqual(login.user.company.name, "Test company"); XCTAssertEqual(login.token, "signed-token")
        StubProtocol.respond = { _ in (404, Data("NOT_FOUND".utf8)) }
        do { let _: LoginResponse = try await api.request("api/auth/login", method: "POST"); XCTFail("Expected host error") }
        catch { XCTAssertTrue(error.localizedDescription.contains("buildflo.example.test")); XCTAssertTrue(error.localizedDescription.contains("wasn't found")) }
    }
    func testVendorEditingPreservesDatesAndDemoFlowsStayOffline() async throws {
        let api = client(); api.demo = DemoTransport()
        StubProtocol.respond = { _ in XCTFail("Demo must stay offline"); return (500, Data()) }
        let vendor: Vendor = try await api.request("api/vendors/demo-vendor-north")
        var draft = VendorDraft(vendor); draft.companyName = "Updated Northline"
        XCTAssertEqual(draft.body["contractStartDate"] as? String, vendor.contractStartDate)
        XCTAssertEqual(draft.body["contractEndDate"] as? String, vendor.contractEndDate)
        XCTAssertNil(draft.body["tagIds"], "Basic edits must not replace service tags")
        let edited: Vendor = try await api.request("api/vendors/\(vendor.id)", method: "PUT", body: draft.body)
        XCTAssertEqual(edited.companyName, "Updated Northline")
        let contact: VendorContact = try await api.request("api/vendors/\(vendor.id)/contacts", method: "POST", body: ["firstName": "Casey", "lastName": "Lane"])
        let contacts: [VendorContact] = try await api.request("api/vendors/\(vendor.id)/contacts")
        XCTAssertTrue(contacts.contains { $0.id == contact.id })
        let comment: VendorComment = try await api.request("api/vendors/\(vendor.id)/comments", method: "POST", body: ["content": "Site visit confirmed", "isPrivate": true])
        let _: VendorComment = try await api.request("api/vendors/\(vendor.id)/comments", method: "POST", body: ["content": "See you there", "parentId": comment.id])
        let comments: [VendorComment] = try await api.request("api/vendors/\(vendor.id)/comments")
        XCTAssertEqual(comments.first?.replies?.count, 1); XCTAssertEqual(comments.first?.isPrivate, true)
    }
    func testContractDatesDoNotShiftWithDeviceTimeZone() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(calendarDateLabel("2026-01-01T00:00:00.000Z", locale: locale), "Jan 1, 2026")
        XCTAssertEqual(calendarDateLabel("2027-01-01T00:00:00.000Z", locale: locale), "Jan 1, 2027")
        XCTAssertEqual(calendarDateLabel(nil, locale: locale), "—")
        XCTAssertEqual(calendarDateLabel("not-a-date", locale: locale), "—")
    }
    func testLocalAPIRoundTrip() async throws {
        guard ProcessInfo.processInfo.environment["BUILDFLO_LIVE_API"] == "YES" else { throw XCTSkip("Run scripts/api-smoke.cjs for the disposable local API test") }
        let production = APIClient(baseURL: APIClient.productionURL)
        do { let _: LoginResponse = try await production.request("api/auth/login", method: "POST", body: [:]); XCTFail("Empty credentials should fail validation") }
        catch let error as APIError { XCTAssertEqual(error.status, 400); XCTAssertEqual(error.message, "Email and password are required") }
        let api = APIClient(baseURL: URL(string: "http://127.0.0.1:3012")!)
        let login: LoginResponse = try await api.request("api/auth/login", method: "POST", body: ["email": "native-ios-smoke@example.test", "password": "disposable-native-test-only"])
        api.token = login.token
        let fixtures: [Project] = try await api.request("api/project")
        let fixture = try XCTUnwrap(fixtures.first { $0.title == "Native schedule fixture" })
        let imported: ProjectSchedule = try await api.request("api/project/\(fixture.id)/schedule")
        XCTAssertEqual(imported.activities.first?.percentComplete, 45)
        XCTAssertEqual(imported.activities.first?.isCritical, true)
        XCTAssertEqual(TimelineDay.parse(imported.activities.first?.plannedStart), TimelineDay.parse("2026-11-01"))
        var projectDraft = ProjectDraft(); projectDraft.title = "Native project test"; projectDraft.startDate = "2026-11-01"; projectDraft.endDate = "2027-01-01"; projectDraft.budget = "50000"
        let project: Project = try await api.request("api/project", method: "POST", body: projectDraft.body)
        let schedule: ProjectSchedule = try await api.request("api/project/\(project.id)/schedule")
        XCTAssertTrue(schedule.activities.isEmpty)
        let milestone: ProjectMilestone = try await api.request("api/project/\(project.id)/milestones", method: "POST", body: ["title": "Site handover", "targetDate": "2027-01-01"])
        let task: ProjectTask = try await api.request("api/project/\(project.id)/tasks", method: "POST", body: ["title": "Inspect site", "priority": "HIGH", "assigneeId": login.user.id, "milestoneId": milestone.id, "dueDate": "2026-11-20"])
        let loadedTask: ProjectTask = try await api.request("api/task/\(task.id)")
        var taskDraft = ProjectTaskDraft(loadedTask); taskDraft.status = "COMPLETED"
        let completed: ProjectTask = try await api.request("api/task/\(task.id)", method: "PATCH", body: taskDraft.body)
        XCTAssertEqual(completed.status, "COMPLETED"); XCTAssertEqual(completed.assignee?.id, login.user.id)
        XCTAssertEqual(completed.milestoneId, milestone.id)
        let comment: TaskComment = try await api.request("api/task/\(task.id)/comments", method: "POST", body: ["content": "Inspection complete"])
        let _: TaskComment = try await api.request("api/task/\(task.id)/comments", method: "POST", body: ["content": "Ready", "parentId": comment.id])
        let taskComments: [TaskComment] = try await api.request("api/task/\(task.id)/comments")
        XCTAssertEqual(taskComments.first?.replies?.count, 1)
        let updatedMilestone: ProjectMilestone = try await api.request("api/milestones/\(milestone.id)", method: "PATCH", body: ["status": "COMPLETED", "completedDate": "2026-11-08T12:00:00Z"])
        XCTAssertEqual(updatedMilestone.status, "COMPLETED")
        let projectDetail: Project = try await api.request("api/project/\(project.id)")
        XCTAssertEqual(projectDetail.metrics?.completedTasks, 1); XCTAssertEqual(projectDetail.projectMilestones?.count, 1)
        var projectEdit = ProjectDraft(projectDetail); projectEdit.title = "Native edited project"
        let editedProject: Project = try await api.request("api/project/\(project.id)", method: "PUT", body: projectEdit.body)
        XCTAssertEqual(editedProject.title, "Native edited project"); XCTAssertEqual(editedProject.budget, 50000)
        let _: SuccessResponse = try await api.request("api/task/\(task.id)", method: "DELETE")
        let vendor: Vendor = try await api.request("api/vendors", method: "POST", body: ["name": "Native Tester", "companyName": "Native vendor test", "type": "SUPPLY", "contractStartDate": "2026-01-01T00:00:00.000Z", "contractEndDate": "2027-01-01T00:00:00.000Z"])
        let directory: [Vendor] = try await api.request("api/vendors"); XCTAssertTrue(directory.contains { $0.id == vendor.id })
        var vendorDraft = VendorDraft(vendor); vendorDraft.phone = "206-555-0100"
        let updatedVendor: Vendor = try await api.request("api/vendors/\(vendor.id)", method: "PUT", body: vendorDraft.body)
        XCTAssertEqual(updatedVendor.contractStartDate, vendor.contractStartDate); XCTAssertEqual(updatedVendor.contractEndDate, vendor.contractEndDate)
        let contact: VendorContact = try await api.request("api/vendors/\(vendor.id)/contacts", method: "POST", body: ["firstName": "Casey", "lastName": "Lane", "isPrimary": true])
        let _: VendorContact = try await api.request("api/vendors/\(vendor.id)/contacts/\(contact.id!)", method: "PUT", body: ["position": "Coordinator"])
        let contacts: [VendorContact] = try await api.request("api/vendors/\(vendor.id)/contacts"); XCTAssertEqual(contacts.first?.position, "Coordinator")
        let _: VendorComment = try await api.request("api/vendors/\(vendor.id)/comments", method: "POST", body: ["content": "Local native test", "isPrivate": true])
        let comments: [VendorComment] = try await api.request("api/vendors/\(vendor.id)/comments"); XCTAssertEqual(comments.first?.content, "Local native test")
        let _: MessageResponse = try await api.request("api/vendors/\(vendor.id)/contacts/\(contact.id!)", method: "DELETE")
        let _: VendorDeletion = try await api.request("api/vendors/\(vendor.id)", method: "DELETE")
        let created: Asset = try await api.request("api/assets", method: "POST", body: ["name": "Native smoke excavator", "type": "EQUIPMENT", "equipmentId": "NATIVE-001", "status": "AVAILABLE"])
        let page: AssetPage = try await api.request("api/assets", query: [.init(name: "page", value: "1"), .init(name: "pageSize", value: "25"), .init(name: "search", value: "NATIVE-001")])
        XCTAssertEqual(page.data.first?.id, created.id)
        let edited: Asset = try await api.request("api/assets/\(created.id)", method: "PATCH", body: ["name": "Native edited excavator"])
        XCTAssertEqual(edited.name, "Native edited excavator")
        let _: CreatedRecord = try await api.request("api/assets/\(created.id)/issues", method: "POST", body: ["title": "Native inspection", "status": "OPEN", "urgency": "HIGH", "meterReadingType": "HOURS", "meterReadingValue": 23.5])
        let issues: [Issue] = try await api.request("api/assets/\(created.id)/issues"); XCTAssertEqual(issues.first?.title, "Native inspection")
        let readings: [MeterReading] = try await api.request("api/assets/\(created.id)/meter-readings"); XCTAssertEqual(readings.first?.value, 23.5)
        let _: CreatedRecord = try await api.request("api/assets/\(created.id)/requests", method: "POST", body: ["purpose": "Native request", "startDate": "2026-11-10"])
        let requests: RequestPage = try await api.request("api/asset-requests", query: [.init(name: "assetId", value: created.id), .init(name: "page", value: "1")]); XCTAssertEqual(requests.items.first?.purpose, "Native request")
        try await api.upload(assetId: created.id, data: Data("Native attachment test".utf8), name: "native-test.txt", mime: "text/plain", category: "DOCUMENT")
        let detail: Asset = try await api.request("api/assets/\(created.id)"); XCTAssertEqual(detail.attachments?.count, 1)
        let attachment = try XCTUnwrap(detail.attachments?.first)
        let _: MessageResponse = try await api.request("api/assets/\(created.id)/attachments", method: "DELETE", query: [.init(name: "attachmentId", value: attachment.id)])
        let _: MessageResponse = try await api.request("api/assets/\(created.id)", method: "DELETE")
    }

    func testProjectDraftsPreserveAssignmentsAndValidateSchedule() async throws {
        let api = client(); api.demo = DemoTransport()
        StubProtocol.respond = { _ in XCTFail("Project demo must stay offline"); return (500, Data()) }
        let project: Project = try await api.request("api/project/demo-project-riverside")
        XCTAssertEqual(project.metrics?.totalTasks, 3)
        var draft = ProjectDraft(project); draft.startDate = "2027-02-02"; draft.endDate = "2027-02-01"
        XCTAssertNotNil(draft.validation); draft.endDate = nil; draft.budget = "nan"; XCTAssertNotNil(draft.validation)
        draft.budget = "0"; XCTAssertNil(draft.validation)
        XCTAssertNil(draft.body["assignedUsers"], "Project edits must preserve server-managed team membership")
        let task: ProjectTask = try await api.request("api/task/demo-task-site")
        var edit = ProjectTaskDraft(task); edit.status = "COMPLETED"
        XCTAssertEqual(edit.body["assigneeId"] as? String, "demo")
        XCTAssertEqual(edit.body["categoryId"] as? String, "demo-category")
        XCTAssertEqual(edit.body["milestoneId"] as? String, "demo-milestone-site")
        let _: ProjectTask = try await api.request("api/task/\(task.id)", method: "PATCH", body: edit.body)
        let comment: TaskComment = try await api.request("api/task/\(task.id)/comments", method: "POST", body: ["content": "Ready for delivery"])
        let _: TaskComment = try await api.request("api/task/\(task.id)/comments", method: "POST", body: ["content": "Confirmed", "parentId": comment.id])
        let comments: [TaskComment] = try await api.request("api/task/\(task.id)/comments")
        XCTAssertEqual(comments.last?.replies?.first?.content, "Confirmed")
        let refreshed: Project = try await api.request("api/project/\(project.id)")
        XCTAssertEqual(refreshed.metrics?.completedTasks, 2)
        let _: SuccessResponse = try await api.request("api/task/\(task.id)", method: "DELETE")
        let remaining: [ProjectTask] = try await api.request("api/project/\(project.id)/tasks")
        XCTAssertFalse(remaining.contains { $0.id == task.id })
    }

    func testGanttCalendarDaysClippingAndMissingDates() async throws {
        let start = try XCTUnwrap(TimelineDay.parse("2026-03-07T23:00:00Z"))
        let end = try XCTUnwrap(TimelineDay.parse("2026-03-10T00:00:00Z"))
        XCTAssertEqual(TimelineDay.distance(start, end), 3, "DST must not shorten a calendar-day interval")
        XCTAssertNil(TimelineDay.parse("2026-02-30")); XCTAssertNil(TimelineDay.parse("invalid"))
        let span = TimelineEntry(id: "1", title: "Test span", status: "ACTIVE", kind: .activity, start: start, finish: end)
        let clipped = try XCTUnwrap(span.interval(in: TimelineDay.adding(2, to: start), days: 1))
        XCTAssertEqual(clipped.start, 0); XCTAssertEqual(clipped.length, 1)
        XCTAssertNil(span.interval(in: TimelineDay.adding(4, to: start), days: 42))
        let reversed = TimelineEntry(id: "2", title: "Invalid", status: "ACTIVE", kind: .activity, start: end, finish: start)
        XCTAssertFalse(reversed.scheduled)
        let api = client(); api.demo = DemoTransport()
        StubProtocol.respond = { _ in XCTFail("Demo schedule must stay offline"); return (500, Data()) }
        let project: Project = try await api.request("api/project/demo-project-riverside")
        let tasks: [ProjectTask] = try await api.request("api/project/demo-project-riverside/tasks")
        let milestones: [ProjectMilestone] = try await api.request("api/project/demo-project-riverside/milestones")
        let schedule: ProjectSchedule = try await api.request("api/project/demo-project-riverside/schedule")
        let rows = TimelineEntry.build(project: project, tasks: tasks, milestones: milestones, activities: schedule.activities)
        XCTAssertEqual(schedule.activities.count, 3)
        XCTAssertEqual(rows.count, 9)
        let due = try XCTUnwrap(rows.first { $0.id == "task-demo-task-site" })
        XCTAssertEqual(due.start, due.finish, "A due-only task must not acquire an invented duration")
        XCTAssertFalse(try XCTUnwrap(rows.first { $0.id == "task-demo-task-permit" }).scheduled)
        XCTAssertEqual(TimelineScale.year.days, 366)
    }

}
