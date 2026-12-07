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
    func testApprovalAvailability() {
        let pending = AssetRequest(id: "r", purpose: "Field work", status: "PENDING")
        XCTAssertTrue(pending.canApprove(role: "ADMIN", assetStatus: "AVAILABLE"))
        for role in ["STAFF", "SUBCONTRACTOR", "CLIENT"] {
            XCTAssertFalse(pending.canApprove(role: role, assetStatus: "AVAILABLE"))
        }
        XCTAssertFalse(pending.canApprove(role: "ADMIN", assetStatus: "IN_USE"))
        let approved = AssetRequest(id: "r", purpose: "Field work", status: "APPROVED")
        XCTAssertFalse(approved.canApprove(role: "ADMIN", assetStatus: "AVAILABLE"))
    }

    func testPendingCountWhenAssetResponseOmitsIt() async throws {
        let api = client()
        StubProtocol.respond = { request in
            XCTAssertEqual(request.url?.path, "/api/assets/one/requests")
            XCTAssertEqual(request.url?.query, "status=PENDING")
            return (200, Data(#"[{"id":"r1","status":"PENDING","purpose":"Job"},{"id":"r2","status":"APPROVED","purpose":"Pickup"}]"#.utf8))
        }
        let count = try await api.pendingRequestCount(for: "one")
        XCTAssertEqual(count, 1)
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
    func testFleetDemoRoundTrip() async throws {
        let api = client()
        api.demo = DemoTransport()
        let fixture: Asset = try await api.request("api/assets/demo-excavator")
        try await verifyRepairCycle(api, asset: fixture)
    }

    func testReportCorrectionsAndHistoryEdits() async throws {
        let api = client()
        api.demo = DemoTransport()
        let path = "api/assets/issues/demo-hood"
        let row: Repair = try await api.request(path)
        var form = ReportCorrection(row)
        XCTAssertTrue(try form.changes(from: row).isEmpty)
        form.person = ""; form.guest = "Crew lead"; form.reading = "0"; form.unit = "MILES"
        form.date = Date(timeIntervalSince1970: 1760000000)
        try await api.change(path, "PATCH", form.changes(from: row))
        let corrected: Repair = try await api.request(path)
        XCTAssertEqual(corrected.reporter, "Crew lead")
        XCTAssertEqual(reportInstant(corrected.createdAt), form.date)
        XCTAssertEqual(corrected.meterReading?.value, 0)
        let requests = try await api.fleetRequests()
        XCTAssertEqual(requests.first?.asset?.id, "demo-laser")

        let records = "api/assets/demo-truck/maintenance/records"
        try await api.change(records, "PATCH", ["id":"demo-filter", "previous":45.5, "cost":0])
        do {
            try await api.change(records, "PATCH", ["id":"demo-filter", "previous":45.5, "cost":10])
            XCTFail("A stale service edit overwrote the new value")
        } catch let error as APIError { XCTAssertEqual(error.status, 409) }
        let page: MaintenancePage = try await api.request("api/assets/demo-truck/maintenance")
        XCTAssertEqual(page.records?.first?.cost, 0)
    }

    func testOrderDraftRestoresReviewedLinksNotesAndVersionForTheSameAccount() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let user = DemoTransport.user
        let file = SavedOrderDraft.file(in: folder, server: APIClient.productionURL, user: user, orderID: "order-1")
        let other = User(id: "other", email: user.email, firstName: user.firstName, lastName: user.lastName,
                         role: user.role, company: user.company)
        XCTAssertNotEqual(file, SavedOrderDraft.file(in: folder, server: APIClient.productionURL, user: other, orderID: "order-1"))
        XCTAssertNotEqual(file, SavedOrderDraft.file(in: folder, server: APIClient.productionURL, user: user, orderID: "order-2"))
        let draft = SavedOrderDraft(version: "original", asset: nil, title: "Shop intake",
                                   nodes: [.element("strong", [.text("Check latch")])], status: "IN_PROGRESS",
                                   scheduled: true, hasEnd: true, start: Date(), end: Date(), assignee: "mechanic",
                                   estimates: ["estimatedCost":"0"], links: ["issue-1"])
        try draft.write(to: file)
        let restored = try SavedOrderDraft.read(from: file)
        XCTAssertEqual(restored.version, draft.version)
        XCTAssertEqual(restored.links, draft.links)
        XCTAssertEqual(restored.estimates, draft.estimates)
        XCTAssertEqual(restored.assignee, draft.assignee)
        guard case .element("strong", let children) = restored.nodes.first,
              case .text("Check latch") = children.first else { return XCTFail("Rich text was lost") }
    }

    func testLocalFleetRoundTrip() async throws {
        let mode = ProcessInfo.processInfo.environment["BUILDFLO_LIVE_API"]
        try XCTSkipUnless(mode == "YES" || mode == "FLEET_PREVIEW", "Requires the disposable local fleet API fixture.")
        let port = mode == "FLEET_PREVIEW" ? 3101 : 3012
        let api = APIClient(baseURL: URL(string: "http://127.0.0.1:\(port)")!)
        let login: LoginResponse = try await api.request("api/auth/login", method: "POST", body: ["email":"native-ios-smoke@example.test","password":"disposable-native-test-only"])
        api.token = login.token
        let types = try await api.assetTypes()
        XCTAssertTrue(types.contains { $0.key == "VEHICLE" })
        let fixture: Asset = try await api.request("api/assets", method: "POST", body: ["name":"Fleet repair test","equipmentId":"FLEET-001","type":"VEHICLE","status":"AVAILABLE","licensePlate":"FLEET-041","purchaseCost":6000])
        try await verifyRepairCycle(api, asset: fixture)
        let result: AssetPage = try await api.request("api/assets",query:[.init(name:"page",value:"1"),.init(name:"search",value:"FLEET041"),.init(name:"sortField",value:"hours")])
        XCTAssertEqual(result.data.first?.hours,125)
        XCTAssertEqual(result.data.first?.purchaseCost,6000)
        let _: MessageResponse = try await api.request("api/assets/\(fixture.id)",method:"DELETE")
    }

    private func verifyRepairCycle(_ api: APIClient, asset: Asset) async throws {
        let root = "api/assets/\(asset.id)"
        try await api.change("api/assets","PATCH",["assetIds":[asset.id],"changes":["category":"Fleet review","status":"AVAILABLE","currentYardId":NSNull(),"currentProjectId":NSNull()]])
        let after: Asset = try await api.request(root)
        XCTAssertEqual(after.category,"Fleet review")
        let issue: CreatedRecord = try await api.request(root + "/issues",method:"POST",body:["title":"Hood sticks","urgency":"HIGH","meterReadingType":"HOURS","meterReadingValue":125])
        let triage: [Repair] = try await api.request("api/assets/issues",query:[.init(name:"assetId",value:asset.id)])
        XCTAssertEqual(triage.first { $0.id == issue.id }?.meterReading?.value,125)
        let format: [RepairNode] = [.element("ol",[.element("li",[.element("strong",[.text("Inspect latch")])])])]
        let created: CreatedRecord = try await api.request("api/work-orders",method:"POST",body:["assetId":asset.id,"issueIds":[issue.id],"title":"","descriptionFormat":try JSONSerialization.jsonObject(with:JSONEncoder().encode(format)),"scheduledDate":"2027-01-01","scheduledEndDate":"2027-01-03"])
        let path = "api/work-orders/\(created.id)"
        let order: RepairOrder = try await api.request(path)
        XCTAssertEqual(order.issues?.first?.issue.status,"IN_PROGRESS")
        XCTAssertNotNil(order.descriptionFormat)
        XCTAssertFalse(order.title.isEmpty)
        let issuePath = "api/assets/issues/\(issue.id)"
        try await api.change(issuePath,"PATCH",["title":"Replace hood latch","urgency":"URGENT"])
        try await api.change(issuePath + "/comments","POST",["content":"Check release cable"])
        try await api.change(issuePath + "/parts","POST",["name":"Latch","clientPartId":UUID().uuidString])
        let repaired: Repair = try await api.request(issuePath)
        let part = try XCTUnwrap(repaired.parts?.first)
        try await api.change(issuePath + "/parts","PATCH",["checked":true],query:[.init(name:"partId",value:part.id)])
        let extra: CreatedRecord = try await api.request(root + "/issues",method:"POST",body:["title":"Replace cable","urgency":"MEDIUM","workOrderId":created.id,"clientIssueId":UUID().uuidString])
        try await api.change(path + "/issues","PATCH",["issueId":extra.id,"neighborId":issue.id,"direction":"up"])
        let moved: RepairOrder = try await api.request(path)
        XCTAssertEqual(moved.issues?.first?.issue.id,extra.id)
        try await api.change(path + "/issues","DELETE",query:[.init(name:"issueId",value:extra.id)])
        try await api.change(path + "/issues","POST",["issueIds":[extra.id],"addMissing":true])
        let linked: RepairOrder = try await api.request(path)
        XCTAssertEqual(linked.issues?.count,2)
        XCTAssertEqual(linked.issues?.first?.issue.parts?.first?.checked,true)
        XCTAssertEqual(linked.issues?.first?.issue.comments?.first?.content,"Check release cable")
        if api.demo == nil {
            for folder in [issuePath,path] { try await api.upload(path:folder + "/attachments",data:Data("Service notes".utf8),name:"notes.txt",mime:"text/plain",category:"DOCUMENT") }
            let files: [Attachment] = try await api.request(root + "/attachments")
            XCTAssertEqual(Set(files.compactMap { $0.source?.kind }),["issue","order"])
            for file in files { try await api.change((file.source?.kind == "order" ? path : issuePath) + "/attachments","DELETE",query:[.init(name:"attachmentId",value:file.id)]) }
        }
        let _: CreatedRecord = try await api.request(root + "/maintenance",method:"POST",body:["title":"Periodic service","type":"RECURRING","intervalDays":30,"nextDueDate":"2027-02-02","tasks":[["title":"Change oil"],["title":"Inspect filter"]]])
        let initial: MaintenancePage = try await api.request(root + "/maintenance")
        let schedule = try XCTUnwrap(initial.schedules.first)
        let template = "api/maintenance/\(schedule.id)"
        try await api.change(template + "/template","PATCH",["version":schedule.updatedAt,"cycle":schedule.cycle,"tasks":schedule.tasks.map { ["id":$0.id,"title":$0.title,"description":"Inspect and record"] }])
        let edited: MaintenancePage = try await api.request(root + "/maintenance")
        let current = try XCTUnwrap(edited.schedules.first)
        try await api.change(template + "/template","POST",["version":current.updatedAt,"cycle":current.cycle,"taskIds":[current.tasks[0].id],"workOrderId":created.id])
        let applied: MaintenancePage = try await api.request(root + "/maintenance")
        XCTAssertNotNil(applied.schedules.first?.tasks.first?.issueId)
        XCTAssertNil(applied.schedules.first?.tasks.last?.issueId)
        try await api.change(template + "/complete","POST",["cycle":current.cycle,"performedDate":"2027-02-02"])
        let next: MaintenancePage = try await api.request(root + "/maintenance")
        XCTAssertEqual(next.schedules.first?.cycle,current.cycle + 1)
        XCTAssertNil(next.schedules.first?.tasks.first?.issueId)
        let latest: RepairOrder = try await api.request(path)
        try await api.change(path,"PATCH",["status":"COMPLETED","expectedUpdatedAt":latest.updatedAt])
        let finished: RepairOrder = try await api.request(path)
        XCTAssertTrue(finished.issues?.allSatisfy { $0.issue.closed } == true)
        let scoped: [RepairOrder] = try await api.request("api/work-orders",query:[.init(name:"assetId",value:asset.id)])
        XCTAssertTrue(scoped.contains { $0.id == created.id })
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
