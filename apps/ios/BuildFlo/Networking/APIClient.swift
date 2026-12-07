import Foundation

struct APIError: LocalizedError {
    let message: String
    var status: Int?
    var errorDescription: String? { message }
}
@MainActor final class APIClient {
    static let productionURL = URL(string: "https://buildfloapp.com")!
    let baseURL: URL
    let session: URLSession
    var token: String?
    var expired: (() -> Void)?
    #if DEBUG
    var demo: DemoTransport?
    #endif
    init(baseURL: URL, session: URLSession = URLSession(configuration: .ephemeral)) { self.baseURL = baseURL; self.session = session }
    func pendingRequestCount(for assetId: String) async throws -> Int {
        // Older asset detail responses omit the count and embed only the ten most recent requests.
        let requests: [AssetRequest] = try await request(
            "api/assets/\(assetId)/requests", query: [.init(name: "status", value: "PENDING")]
        )
        return requests.filter { $0.status == "PENDING" }.count
    }
    func assetTypes() async throws -> [AssetType] {
        do { return try await request("api/asset-types") }
        catch let error as APIError where error.status == 404 {
            return ["VEHICLE","EQUIPMENT","TOOL"].map { AssetType(key: $0, name: displayName($0), isActive: true) }
        }
    }
    func endpoint(_ path: String, query: [URLQueryItem] = []) -> URL {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        components.queryItems = query.isEmpty ? nil : query
        return components.url!
    }
    func request<T: Decodable>(_ path: String, method: String = "GET", query: [URLQueryItem] = [], body: [String: Any]? = nil) async throws -> T {
        #if DEBUG
        if let demo { return try JSONDecoder().decode(T.self, from: demo.respond(path, method: method, query: query, body: body)) }
        #endif
        var request = URLRequest(url: endpoint(path, query: query)); request.httpMethod = method
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body); request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let data = try await send(request)
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch { throw APIError(message: "BuildFlo returned a response this app couldn't read. Please update the app or contact support.") }
    }
    func send(_ original: URLRequest) async throws -> Data {
        var request = original; request.timeoutInterval = 30
        let sentToken = token
        if let sentToken { request.setValue("Bearer \(sentToken)", forHTTPHeaderField: "Authorization") }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError(message: "The server returned an unexpected response.") }
        if http.statusCode == 401 && sentToken != nil && token == sentToken { expired?(); throw APIError(message: "Your session has expired. Please sign in again.", status: 401) }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            let fallback = http.statusCode == 404
                ? "This service wasn't found on \(baseURL.host ?? "the server"). Please update the app or contact support."
                : "Couldn't complete the request (HTTP \(http.statusCode)). Please try again."
            throw APIError(message: message ?? fallback, status: http.statusCode)
        }
        return data
    }
    func upload(assetId: String, data: Data, name: String, mime: String, category: String) async throws {
        try await upload(path: "api/assets/\(assetId)/attachments", data: data, name: name, mime: mime, category: category)
    }
    func upload(path: String, data: Data, name: String, mime: String, category: String) async throws {
        #if DEBUG
        if demo != nil { throw APIError(message: "Sign in to upload files. Demo mode never uploads your documents.") }
        #endif
        guard data.count <= 10 * 1024 * 1024 else { throw APIError(message: "\(name) exceeds the 10 MB limit.") }
        let boundary = "BuildFlo-\(UUID().uuidString)"
        let safeName = name.replacingOccurrences(of: "\"", with: "_").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"category\"\r\n\r\n\(category)\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\nContent-Type: \(mime)\r\n\r\n".utf8)
        body.append(data); body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        var request = URLRequest(url: endpoint(path)); request.httpMethod = "POST"; request.httpBody = body
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        _ = try await send(request)
    }
    func attachmentURL(_ attachment: Attachment) throws -> URL {
        guard let url = URL(string: attachment.url, relativeTo: baseURL)?.absoluteURL, url.scheme == baseURL.scheme, url.host == baseURL.host, url.port == baseURL.port else { throw APIError(message: "This attachment is not hosted on your BuildFlo server.") }
        return url
    }
}
struct MessageResponse: Decodable { var message: String? }
