#if DEBUG
import Foundation

@MainActor final class DemoVendors {
    let categories: [[String: Any]] = [["id": "demo-trade-electrical", "name": "Electrical", "isActive": true], ["id": "demo-trade-materials", "name": "Building materials", "isActive": true]]
    var vendors: [[String: Any]] = [
        ["id": "demo-vendor-north", "name": "Jordan Lee", "companyName": "Northline Electrical", "type": "SUPPLY_AND_INSTALLATION", "isActive": true, "email": "jordan@example.test", "phone": "206-555-0142", "city": "Everett", "state": "WA", "categoryId": "demo-trade-electrical", "scopeOfWork": "Commercial wiring, temporary site power and electrical inspections.", "paymentTerms": "Net 30", "notes": "Sample vendor for exploring BuildFlo.", "contractStartDate": "2026-01-01T00:00:00.000Z", "contractEndDate": "2027-01-01T00:00:00.000Z"],
        ["id": "demo-vendor-cascade", "name": "Sam Rivera", "companyName": "Cascade Building Supply", "type": "SUPPLY", "isActive": true, "email": "sam@example.test", "city": "Seattle", "state": "WA", "categoryId": "demo-trade-materials"],
        ["id": "demo-vendor-form", "name": "Taylor Brooks", "companyName": "Evergreen Formwork", "type": "INSTALLATION", "isActive": false]
    ]
    var contacts: [String: [[String: Any]]] = ["demo-vendor-north": [["id": "demo-contact-jordan", "firstName": "Jordan", "lastName": "Lee", "position": "Project coordinator", "email": "jordan@example.test", "phone": "206-555-0142", "isPrimary": true, "isBilling": false]]]
    var comments: [String: [[String: Any]]] = [:]
    private func expanded(_ vendor: [String: Any]) -> [String: Any] {
        var result = vendor; let id = vendor["id"] as! String
        result["category"] = categories.first { $0["id"] as? String == vendor["categoryId"] as? String }
        result["contacts"] = contacts[id] ?? []; result["tags"] = []; result["projectVendors"] = []; result["reviews"] = []
        return result
    }
    func respond(_ path: String, method: String, body: [String: Any]?) throws -> Data {
        let parts = path.split(separator: "/").map(String.init)
        var output: Any
        if path == "api/vendor-categories" { output = categories }
        else if path == "api/vendors" {
            if method == "POST" { var item = body ?? [:]; item["id"] = UUID().uuidString; item["isActive"] = true; vendors.append(item); output = expanded(item) }
            else { output = vendors.map(expanded) }
        } else {
            guard parts.count >= 3, let index = vendors.firstIndex(where: { $0["id"] as? String == parts[2] }) else { throw APIError(message: "Demo vendor not found.") }
            let id = parts[2]
            if parts.count == 3 {
                if method == "DELETE" { vendors.remove(at: index); output = ["message": "Vendor deleted successfully"] }
                else { if method == "PUT" { vendors[index].merge(body ?? [:]) { _, new in new } }; output = expanded(vendors[index]) }
            } else if parts[3] == "contacts" {
                if parts.count == 5 {
                    guard let contactIndex = contacts[id]?.firstIndex(where: { $0["id"] as? String == parts[4] }) else { throw APIError(message: "Demo contact not found.") }
                    if method == "DELETE" { contacts[id]!.remove(at: contactIndex); output = ["message": "Contact removed"] }
                    else { contacts[id]![contactIndex].merge(body ?? [:]) { _, new in new }; output = contacts[id]![contactIndex] }
                } else if method == "POST" {
                    var item = body ?? [:]; item["id"] = UUID().uuidString
                    if item["isPrimary"] as? Bool == true { for index in contacts[id, default: []].indices { contacts[id]![index]["isPrimary"] = false } }
                    contacts[id, default: []].append(item); output = item
                } else { output = contacts[id] ?? [] }
            } else if parts[3] == "comments" {
                if method == "POST" {
                    var item = body ?? [:]; item["id"] = UUID().uuidString; item["createdAt"] = ISO8601DateFormatter().string(from: Date()); item["author"] = ["firstName": "Alex", "lastName": "Morgan"]
                    if let parent = body?["parentId"] as? String, let index = comments[id]?.firstIndex(where: { $0["id"] as? String == parent }) { var replies = comments[id]![index]["replies"] as? [[String: Any]] ?? []; replies.append(item); comments[id]![index]["replies"] = replies }
                    else { comments[id, default: []].insert(item, at: 0) }
                    output = item
                } else { output = comments[id] ?? [] }
            } else { throw APIError(message: "This vendor tool is available on the web.") }
        }
        return try JSONSerialization.data(withJSONObject: output)
    }
}
#endif
