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
    func testLocalAPIRoundTrip() async throws {
        guard ProcessInfo.processInfo.environment["BUILDFLO_LIVE_API"] == "YES" else { throw XCTSkip("Run scripts/api-smoke.cjs for the disposable local API test") }
        let api = APIClient(baseURL: URL(string: "http://127.0.0.1:3012")!)
        let login: LoginResponse = try await api.request("api/auth/login", method: "POST", body: ["email": "native-ios-smoke@example.test", "password": "disposable-native-test-only"])
        api.token = login.token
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

}
