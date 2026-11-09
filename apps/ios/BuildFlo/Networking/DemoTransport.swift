#if DEBUG
import Foundation

/// Explicit, in-memory sample data. Never reaches a network or writes a company record.
@MainActor final class DemoTransport {
    private let vendorDemo = DemoVendors()
    private let projectDemo = DemoProjects()
    static let user = User(id: "demo", email: "alex@example.test", firstName: "Alex", lastName: "Morgan", role: "ADMIN", company: Company(id: "demo-company", name: "BuildFlo Demo", currency: "USD"))
    var assets: [[String: Any]] = [
        ["id": "demo-excavator", "equipmentId": "EQ-014", "name": "CAT 320 Excavator", "type": "EQUIPMENT", "status": "AVAILABLE", "category": "Earthmoving", "make": "Caterpillar", "model": "320", "year": 2023, "currentLocation": "North yard", "serialNumber": "DEMO-CAT-320", "purchaseCost": 185000, "description": "Tracked excavator with a general-purpose bucket. Sample record for exploring BuildFlo.", "notes": "Inspect tracks and hydraulic lines before each use."],
        ["id": "demo-truck", "equipmentId": "VH-008", "name": "Ford F-250 Crew Cab", "type": "VEHICLE", "status": "IN_USE", "category": "Fleet", "make": "Ford", "model": "F-250", "year": 2024, "currentLocation": "Riverside project"],
        ["id": "demo-loader", "equipmentId": "EQ-021", "name": "Bobcat S650", "type": "EQUIPMENT", "status": "UNDER_MAINTENANCE", "category": "Earthmoving", "currentLocation": "Service workshop"],
        ["id": "demo-laser", "equipmentId": "TL-042", "name": "Rotary Laser Level", "type": "TOOL", "status": "AVAILABLE", "category": "Surveying", "currentLocation": "Tool storage"],
        ["id": "demo-tablet", "equipmentId": "IT-003", "name": "Site iPad Pro", "type": "TECHNOLOGY", "status": "AVAILABLE", "category": "Technology", "currentLocation": "Site office"],
        ["id": "demo-retired", "equipmentId": "EQ-002", "name": "Retired Plate Compactor", "type": "EQUIPMENT", "status": "RETIRED", "category": "Compaction", "currentLocation": "North yard"]
    ]
    var issues: [String: [[String: Any]]] = [:], requests: [String: [[String: Any]]] = [:], readings: [String: [[String: Any]]] = [:]
    func respond(_ path: String, method: String, query: [URLQueryItem], body: [String: Any]?) throws -> Data {
        if path == "api/project" || path.hasPrefix("api/project/") || path.hasPrefix("api/task/") || path.hasPrefix("api/milestones/") || path == "api/users" { return try projectDemo.respond(path, method: method, body: body) }
        if path.hasPrefix("api/vendors") || path == "api/vendor-categories" { return try vendorDemo.respond(path, method: method, body: body) }
        let q = Dictionary(query.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, last in last })
        let parts = path.split(separator: "/").map(String.init); var output: Any = [String: String]()
        if path == "api/asset-types" { output = ["EQUIPMENT", "VEHICLE", "TOOL", "TECHNOLOGY"].map { ["key": $0, "name": displayName($0), "isActive": true] as [String: Any] } }
        else if path == "api/asset-categories" { output = ["Earthmoving", "Fleet", "Surveying", "Technology"] }
        else if path == "api/asset-statuses" { output = [[String: Any]]() }
        else if path == "api/assets" {
            if method == "POST" { var item = body ?? [:]; item["id"] = UUID().uuidString; assets.append(item); output = item }
            else {
                let statuses = q["statuses"].flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? assetStatuses
                let found = assets.filter { item in statuses.contains(item["status"] as? String ?? "") && (q["type"] == nil || q["type"] == item["type"] as? String) && (q["category"] == nil || q["category"] == item["category"] as? String) && ((q["search"] ?? "").isEmpty || "\(item["name"] ?? "") \(item["equipmentId"] ?? "")".localizedCaseInsensitiveContains(q["search"]!)) }.sorted { String(describing: $0[q["sortField"] ?? "equipmentId"] ?? "") < String(describing: $1[q["sortField"] ?? "equipmentId"] ?? "") }
                let page = max(1, Int(q["page"] ?? "1") ?? 1), size = 25
                output = ["data": Array(found.dropFirst((page - 1) * size).prefix(size)), "pagination": ["page": page, "pageSize": size, "total": found.count, "totalPages": max(1, (found.count + size - 1) / size)]]
            }
        } else if path == "api/asset-requests" { let items = requests[q["assetId"] ?? ""] ?? []; output = ["items": items, "total": items.count, "page": 1, "totalPages": 1] }
        else if parts.count >= 4 && parts[2] == "issues" {
            let issueId = parts[3]
            guard let key = issues.keys.first(where: { issues[$0]?.contains { $0["id"] as? String == issueId } == true }), let index = issues[key]?.firstIndex(where: { $0["id"] as? String == issueId }) else { throw APIError(message: "Demo issue not found.") }
            if parts.count == 5 && method == "POST" { var comment = body ?? [:]; comment["id"] = UUID().uuidString; comment["createdAt"] = ISO8601DateFormatter().string(from: Date()); var comments = issues[key]![index]["comments"] as? [[String: Any]] ?? []; comments.append(comment); issues[key]![index]["comments"] = comments; output = comment }
            else { if method == "PATCH" { issues[key]![index].merge(body ?? [:]) { _, new in new } }; output = issues[key]![index] }
        } else if parts.count >= 3 && parts[1] == "assets" {
            let id = parts[2]
            guard let index = assets.firstIndex(where: { $0["id"] as? String == id }) else { throw APIError(message: "This demo asset no longer exists.") }
            if parts.count == 3 {
                if method == "DELETE" { assets.remove(at: index); output = ["message": "Deleted"] }
                else { if method == "PATCH" { assets[index].merge(body ?? [:]) { _, new in new } }; var item = assets[index]; item["attachments"] = []; item["maintenanceRecords"] = []; item["_count"] = ["issues": (issues[id] ?? []).filter { ["OPEN", "IN_PROGRESS"].contains($0["status"] as? String ?? "") }.count, "requests": requests[id]?.count ?? 0]; item["pendingRequestCount"] = requests[id]?.count ?? 0; output = item }
            } else {
                let kind = parts[3]
                if method == "POST" { var item = body ?? [:]; item["id"] = UUID().uuidString; item["createdAt"] = ISO8601DateFormatter().string(from: Date())
                    switch kind { case "issues": item["comments"] = []; issues[id, default: []].insert(item, at: 0)
                    case "requests": item["status"] = "PENDING"; requests[id, default: []].insert(item, at: 0)
                    case "meter-readings": readings[id, default: []].insert(item, at: 0)
                    default: throw APIError(message: "This action is unavailable in demo mode.") }; output = item
                } else { switch kind { case "issues": output = issues[id] ?? []; case "requests": output = requests[id] ?? []; case "meter-readings": output = readings[id] ?? []; default: throw APIError(message: "This action is unavailable in demo mode.") } }
            }
        } else { throw APIError(message: "This action is unavailable in demo mode.") }
        return try JSONSerialization.data(withJSONObject: output)
    }
}
#endif
