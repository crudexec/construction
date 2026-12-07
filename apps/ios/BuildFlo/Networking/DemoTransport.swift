#if DEBUG
import Foundation

/// Explicit, in-memory sample data. Never reaches a network or writes a company record.
@MainActor final class DemoTransport {
    private let vendorDemo = DemoVendors()
    private let projectDemo = DemoProjects()
    static let user = User(id: "demo", email: "alex@example.test", firstName: "Alex", lastName: "Morgan", role: "ADMIN", company: Company(id: "demo-company", name: "BuildFlo Demo", currency: "USD"))
    var assets: [[String: Any]] = [
        ["id": "demo-excavator", "equipmentId": "EQ-014", "name": "CAT 320 Excavator", "type": "EQUIPMENT", "status": "AVAILABLE", "category": "Earthmoving", "make": "Caterpillar", "model": "320", "year": 2023, "currentLocation": "North yard", "serialNumber": "DEMO-CAT-320", "hours": 1432.5, "purchaseCost": 185000, "description": "Tracked excavator with a general-purpose bucket. Sample record for exploring BuildFlo.", "notes": "Inspect tracks and hydraulic lines before each use."],
        ["id": "demo-truck", "equipmentId": "VH-008", "name": "Ford F-250 Crew Cab", "type": "VEHICLE", "status": "IN_USE", "category": "Fleet", "licensePlate": "DEMO-008", "make": "Ford", "model": "F-250", "year": 2024, "currentLocation": "Riverside project"],
        ["id": "demo-loader", "equipmentId": "EQ-021", "name": "Bobcat S650", "type": "EQUIPMENT", "status": "UNDER_MAINTENANCE", "category": "Earthmoving", "currentLocation": "Service workshop"],
        ["id": "demo-laser", "equipmentId": "TL-042", "name": "Rotary Laser Level", "type": "TOOL", "status": "AVAILABLE", "category": "Surveying", "currentLocation": "Tool storage"],
        ["id": "demo-tablet", "equipmentId": "IT-003", "name": "Site iPad Pro", "type": "TECHNOLOGY", "status": "AVAILABLE", "category": "Technology", "currentLocation": "Site office"],
        ["id": "demo-retired", "equipmentId": "EQ-002", "name": "Retired Plate Compactor", "type": "EQUIPMENT", "status": "RETIRED", "category": "Compaction", "currentLocation": "North yard"]
    ]
    var issues: [String: [[String: Any]]] = [:], requests: [String: [[String: Any]]] = [:], readings: [String: [[String: Any]]] = [:]
    var orders: [String: Row] = [:], schedules: [String: Row] = [:]
    var serviceRecords: [String: [Row]] = [:], inspections: [String: [Row]] = [:]
    init() {
        let stamp = ISO8601DateFormatter().string(from: Date())
        requests["demo-laser"] = [
            ["id": "demo-layout-request", "purpose": "Foundation layout", "status": "PENDING", "startDate": stamp, "createdAt": stamp,
             "requester": ["id": "demo-casey", "firstName": "Casey", "lastName": "Reed"]]
        ]
        serviceRecords["demo-truck"] = [["id": "demo-filter", "title": "Oil filter replacement", "performedDate": stamp, "cost": 45.5, "quantity": 1, "quantityUnit": "filter"]]
        inspections["demo-truck"] = [["id":"demo-dot", "inspectionType":"DOT", "inspectionDate": stamp, "passed": true, "inspectorName": "Casey Reed"]]
        issues["demo-truck"] = [
            ["id":"demo-hood","title":"Hood won’t latch","description":"Reported during the morning walkaround.","status":"OPEN","urgency":"HIGH","createdAt":stamp,"updatedAt":stamp,"reportedById":"demo","reportedBy":["id":"demo","firstName":"Alex","lastName":"Morgan"]],
            ["id":"demo-cable","title":"Inspect release cable","status":"OPEN","urgency":"MEDIUM","createdAt":stamp,"updatedAt":stamp]
        ]
        schedules["demo-service"] = ["id":"demo-service","assetId":"demo-truck","title":"Monthly truck inspection","type":"RECURRING","intervalDays":30,"cycle":1,"isActive":true,"nextDueDate":stamp,"updatedAt":stamp,"tasks":[["id":"demo-oil","title":"Check oil level"],["id":"demo-brakes","title":"Inspect brakes","description":"Check pad wear and fluid level."]]]
    }
    func respond(_ path: String, method: String, query: [URLQueryItem], body: [String: Any]?) throws -> Data {
        if path == "api/project" || path.hasPrefix("api/project/") || path.hasPrefix("api/task/") || path.hasPrefix("api/milestones/") || path == "api/users" { return try projectDemo.respond(path, method: method, body: body) }
        if path.hasPrefix("api/vendors") || path == "api/vendor-categories" { return try vendorDemo.respond(path, method: method, body: body) }
        let q = Dictionary(query.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { _, last in last })
        let route = path.split(separator: "/")
        if method == "POST", route.count == 4, route[1] == "asset-requests", ["approve", "reject", "return"].contains(String(route[3])) {
            let id = String(route[2])
            guard let assetKey = requests.first(where: { $0.value.contains { $0["id"] as? String == id } })?.key,
                  let index = requests[assetKey]?.firstIndex(where: { $0["id"] as? String == id }),
                  let assetIndex = assets.firstIndex(where: { $0["id"] as? String == assetKey }) else {
                throw APIError(message: "Request not found.")
            }
            let state = requests[assetKey]?[index]["status"] as? String
            if route[3] == "reject", state == "PENDING" {
                requests[assetKey]?[index]["status"] = "REJECTED"
                return Data("{}".utf8)
            }
            if route[3] == "return", state == "APPROVED" {
                requests[assetKey]?[index]["status"] = "RETURNED"
                assets[assetIndex]["currentAssignee"] = nil
                assets[assetIndex]["status"] = body?["condition"] as? String == "DAMAGED" ? "LOST_DAMAGED" : "AVAILABLE"
                return Data("{}".utf8)
            }
            guard route[3] == "approve", state == "PENDING",
                  assets[assetIndex]["status"] as? String == "AVAILABLE" else {
                throw APIError(message: "The request or asset is no longer available for approval.")
            }
            requests[assetKey]?[index]["status"] = "APPROVED"
            assets[assetIndex]["status"] = "IN_USE"
            assets[assetIndex]["currentAssignee"] = requests[assetKey]?[index]["requester"]
            return try JSONSerialization.data(withJSONObject: ["message": "Request approved successfully"])
        }
        if let result = try fleetResponse(path, method, q, body ?? [:]) { return try JSONSerialization.data(withJSONObject: result) }
        let parts = path.split(separator: "/").map(String.init); var output: Any = [String: String]()
        if path == "api/asset-types" { output = ["EQUIPMENT", "VEHICLE", "TOOL", "TECHNOLOGY"].map { ["key": $0, "name": displayName($0), "isActive": true] as [String: Any] } }
        else if path == "api/asset-categories" { output = ["Earthmoving", "Fleet", "Surveying", "Technology"] }
        else if path == "api/asset-statuses" { output = [[String: Any]]() }
        else if path == "api/assets" {
            if method == "POST" { var item = body ?? [:]; item["id"] = UUID().uuidString; assets.append(item); output = item }
            else {
                let statuses = q["statuses"].flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? assetStatuses
                let term = q["search"] ?? ""
                let normalized = term.filter { $0.isLetter || $0.isNumber }
                let matched = assets.filter { item in
                    let text = ["name","equipmentId","licensePlate"].compactMap { item[$0] as? String }.joined(separator: " ")
                    let plate = (item["licensePlate"] as? String ?? "").filter { $0.isLetter || $0.isNumber }
                    return statuses.contains(item["status"] as? String ?? "") && (q["type"] == nil || q["type"] == item["type"] as? String) && (q["category"] == nil || q["category"] == item["category"] as? String) && (term.isEmpty || text.localizedCaseInsensitiveContains(term) || (!normalized.isEmpty && plate.localizedCaseInsensitiveContains(normalized)))
                }
                let sortField = q["sortField"] ?? "equipmentId"
                let key = ["cost":"purchaseCost","location":"currentLocation"][sortField] ?? sortField
                let found = matched.sorted { a,b in
                    let left = a[key], right = b[key]
                    if left == nil || right == nil { return left != nil }
                    let result = String(describing:left!).localizedStandardCompare(String(describing:right!))
                    return q["sortDirection"] == "desc" ? result == .orderedDescending : result == .orderedAscending
                }
                let page = max(1, Int(q["page"] ?? "1") ?? 1), size = 25
                output = ["data": Array(found.dropFirst((page - 1) * size).prefix(size)), "pagination": ["page": page, "pageSize": size, "total": found.count, "totalPages": max(1, (found.count + size - 1) / size)]]
            }
        } else if path == "api/asset-requests" { let items = requests.filter { q["assetId"] == nil || q["assetId"] == $0.key }.flatMap { key, rows in
                rows.map { request in var row = request; row["asset"] = assets.first { $0["id"] as? String == key }; return row }
            }; output = ["items": items, "total": items.count, "page": 1, "totalPages": 1] }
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
                else { if method == "PATCH" { assets[index].merge(body ?? [:]) { _, new in new } }; var item = assets[index]; item["attachments"] = []; item["maintenanceRecords"] = []; item["_count"] = ["issues": (issues[id] ?? []).filter { ["OPEN", "IN_PROGRESS"].contains($0["status"] as? String ?? "") }.count, "requests": requests[id]?.count ?? 0]; item["pendingRequestCount"] = (requests[id] ?? []).filter { $0["status"] as? String == "PENDING" }.count; output = item }
            } else {
                let kind = parts[3]
                if method == "POST" { var item = body ?? [:]; item["id"] = UUID().uuidString; item["createdAt"] = ISO8601DateFormatter().string(from: Date())
                    switch kind { case "issues": item["comments"] = []; issues[id, default: []].insert(item, at: 0)
                    case "requests":
                        item["status"] = "PENDING"
                        item["requester"] = ["id": Self.user.id, "firstName": Self.user.firstName, "lastName": Self.user.lastName]
                        requests[id, default: []].insert(item, at: 0)
                    case "meter-readings": readings[id, default: []].insert(item, at: 0)
                    default: throw APIError(message: "This action is unavailable in demo mode.") }; output = item
                } else { switch kind { case "issues": output = issues[id] ?? []; case "requests": output = requests[id] ?? []; case "meter-readings": output = readings[id] ?? []; default: throw APIError(message: "This action is unavailable in demo mode.") } }
            }
        } else { throw APIError(message: "This action is unavailable in demo mode.") }
        return try JSONSerialization.data(withJSONObject: output)
    }
}
#endif
