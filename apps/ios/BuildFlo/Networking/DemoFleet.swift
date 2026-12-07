#if DEBUG
import Foundation

extension DemoTransport {
    typealias Row = [String: Any]
    private var now: String {
        let formatter = ISO8601DateFormatter(); formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: Date())
    }
    private func issueList(_ assetId: String) -> [Row] {
        (issues[assetId] ?? []).map { issue in
            var row = issue; row["assetId"] = assetId; row["asset"] = assets.first { $0["id"] as? String == assetId }
            row["attachments"] = []; return row
        }
    }
    private func orderRow(_ order: Row) -> Row {
        var row = order
        let assetId = order["assetId"] as? String ?? ""
        row["asset"] = assets.first { $0["id"] as? String == assetId }
        let repairs = issueList(assetId)
        let linked = (order["issueIds"] as? [String] ?? []).compactMap { id in repairs.first { $0["id"] as? String == id } }
        func closed(_ item: Row) -> Bool { ["RESOLVED","CLOSED"].contains(item["status"] as? String ?? "") }
        row["issues"] = (linked.filter { !closed($0) } + linked.filter(closed)).map { ["issue": $0, "issueId": $0["id"]!] as Row }
        row["importedServiceEntries"] = []
        if order["assignedToId"] as? String == Self.user.id {
            row["assignedTo"] = ["id": Self.user.id, "firstName": Self.user.firstName, "lastName": Self.user.lastName]
        }
        row["attachments"] = []; return row
    }
    private func makeOrder(_ body: Row) -> String {
        let id = UUID().uuidString, asset = body["assetId"] as? String ?? ""
        var row = body; row["id"] = id; row["status"] = "SCHEDULED"; row["createdAt"] = now; row["updatedAt"] = now
        if (row["title"] as? String ?? "").trimmed.isEmpty { row["title"] = "Work order for " + (assets.first { $0["id"] as? String == asset }?["equipmentId"] as? String ?? "asset") }
        orders[id] = row; attach(body["issueIds"] as? [String] ?? [], to: id); return id
    }
    private func attach(_ ids: [String], to orderId: String) {
        guard var row = orders[orderId], let asset = row["assetId"] as? String else { return }
        var links = row["issueIds"] as? [String] ?? []
        for id in ids {
            if !links.contains(id) { links.append(id) }
            if let index = issues[asset]?.firstIndex(where: { $0["id"] as? String == id }), issues[asset]?[index]["status"] as? String == "OPEN" { issues[asset]?[index]["status"] = "IN_PROGRESS" }
        }
        row["issueIds"] = links; row["updatedAt"] = now; orders[orderId] = row
    }
    func fleetResponse(_ path: String, _ method: String, _ q: [String:String], _ body: Row) throws -> Any? {
        let route = path.split(separator: "/").map(String.init)
        if path == "api/asset-yards" { return [["id":"demo-yard","name":"North yard"]] }
        if path == "api/assets/issues" { return (q["assetId"].map { [$0] } ?? Array(issues.keys)).flatMap(issueList) }
        if path == "api/assets", method == "PATCH", let ids = body["assetIds"] as? [String], let fields = body["changes"] as? Row {
            for index in assets.indices where ids.contains(assets[index]["id"] as? String ?? "") {
                assets[index].merge(fields) { _,new in new }
                if fields["currentYardId"] != nil {
                    assets[index]["currentLocation"] = nil; assets[index]["currentYard"] = (fields["currentYardId"] as? String).map { ["id":$0,"name":"North yard"] }
                    let projectData = try respond("api/project",method:"GET",query:[],body:nil)
                    assets[index]["currentProject"] = (try JSONSerialization.jsonObject(with: projectData) as? [Row])?.first { ($0["id"] as? String) == fields["currentProjectId"] as? String }
                }
            }; return ["count":ids.count]
        }
        if route.starts(with:["api","assets","issues"]), route.count >= 4 {
            let id = route[3]
            guard let asset = issues.keys.first(where: { issues[$0]?.contains { $0["id"] as? String == id } == true }),
                  let index = issues[asset]?.firstIndex(where: { $0["id"] as? String == id }) else { throw APIError(message:"Issue not found.") }
            if route.count == 4 && method == "GET" { return issueList(asset).first { $0["id"] as? String == id } }
            if route.count == 4 && method == "PATCH" {
                if let version = body["expectedUpdatedAt"] as? String, version != issues[asset]?[index]["updatedAt"] as? String { throw APIError(message: "Issue changed.", status: 409) }
                issues[asset]?[index].merge(body) { _,new in new }
                if let date = body["reportedAt"] { issues[asset]?[index]["createdAt"] = date }
                if body["reportedById"] != nil {
                    issues[asset]?[index]["reportedBy"] = body["reportedById"] as? String == Self.user.id ?
                        ["id": Self.user.id, "firstName": Self.user.firstName, "lastName": Self.user.lastName] : nil
                }
                issues[asset]?[index]["updatedAt"] = now
                return issues[asset]?[index]
            }
            if route.last == "parts" {
                var parts = issues[asset]?[index]["parts"] as? [Row] ?? []
                if method == "POST" { let key = body["clientPartId"] as? String ?? UUID().uuidString; if !parts.contains(where:{ $0["id"] as? String == key }) { parts.append(["id":key,"name":body["name"] ?? "Part","checked":false]) } }
                else if let i = parts.firstIndex(where: { $0["id"] as? String == q["partId"] }) { if method == "DELETE" { parts.remove(at:i) } else { parts[i]["checked"] = body["checked"] } }
                issues[asset]?[index]["parts"] = parts; return ["success":true]
            }
        }
        if route.starts(with:["api","work-orders"]) {
            if route.count == 2 {
                if method == "POST" { let id = makeOrder(body); return orderRow(orders[id]!) }
                return orders.values.filter { row in (q["assetId"] == nil || row["assetId"] as? String == q["assetId"]) && (q["view"] != "issue-targets" || ["SCHEDULED","IN_PROGRESS"].contains(row["status"] as? String ?? "")) }.map(orderRow)
            }
            let id = route[2]
            guard var order = orders[id], let asset = order["assetId"] as? String else { throw APIError(message:"Work order not found.") }
            if route.count == 3 {
                if method == "PATCH" {
                    if let version = body["expectedUpdatedAt"] as? String, version != order["updatedAt"] as? String { throw APIError(message: "Work order changed.", status: 409) }
                    if let destination = body["assetId"] as? String, destination != asset {
                        guard assets.contains(where: { $0["id"] as? String == destination }),
                              Set(order["issueIds"] as? [String] ?? []).isSubset(of: Set(body["unlinkIds"] as? [String] ?? [])) else {
                            throw APIError(message: "Review the links before changing the asset.", status: 409)
                        }
                        order["issueIds"] = [String]()
                    }
                    if body["status"] as? String == "COMPLETED" {
                        let linked = order["issueIds"] as? [String] ?? []
                        for i in (issues[asset] ?? []).indices where linked.contains(issues[asset]?[i]["id"] as? String ?? "") && ["OPEN","IN_PROGRESS"].contains(issues[asset]?[i]["status"] as? String ?? "") { issues[asset]?[i]["status"] = "RESOLVED" }
                    }
                    let originalTitle = order["title"]; order.merge(body) { _,new in new }; if (order["title"] as? String ?? "").trimmed.isEmpty { order["title"] = originalTitle }
                    order["updatedAt"] = now; orders[id] = order
                }; return orderRow(order)
            }
            if route.last == "issues" {
                var ids = order["issueIds"] as? [String] ?? []
                if method == "POST" { attach(body["issueIds"] as? [String] ?? [],to:id) }
                else {
                    if method == "DELETE" { ids.removeAll { $0 == q["issueId"] } }
                    else if let i = ids.firstIndex(of:body["issueId"] as? String ?? ""), let j = ids.firstIndex(of:body["neighborId"] as? String ?? "") { ids.swapAt(i,j) }
                    orders[id]?["issueIds"] = ids; orders[id]?["updatedAt"] = now
                }; return ["success":true]
            }
        }
        if route.count >= 4, route[1] == "assets", method == "PATCH",
           route.last == "records" || route.last == "inspections" {
            let asset = route[2], service = route.last == "records"
            var rows = (service ? serviceRecords : inspections)[asset] ?? []
            let fields = service ? ["title", "quantity", "cost", "meterReadingAtService"] : ["inspectorName", "certificateNumber", "passed"]
            guard let index = rows.firstIndex(where: { $0["id"] as? String == body["id"] as? String }),
                  let field = fields.first(where: { body[$0] != nil }),
                  (rows[index][field] as? NSObject ?? NSNull()).isEqual(body["previous"]) else {
                throw APIError(message: "The record changed.", status: 409)
            }
            rows[index][field] = body[field]
            if service { serviceRecords[asset] = rows } else { inspections[asset] = rows }
            return ["success": true]
        }
        if route.count == 4, route[1] == "assets" {
            let asset = route[2]
            if route[3] == "inspections", method == "GET" { return inspections[asset] ?? [] }
            if route[3] == "attachments" { return [Row]() }
            if route[3] == "issues", method == "POST" {
                var row = body; let id = body["clientIssueId"] as? String ?? UUID().uuidString
                row["id"] = id; row["createdAt"] = now; row["updatedAt"] = now; row["reportedBy"] = ["firstName":"Alex","lastName":"Morgan"]
                row["status"] = body["workOrderId"] == nil ? "OPEN" : "IN_PROGRESS"; row["urgency"] = body["urgency"] ?? "MEDIUM"
                if let value = body["meterReadingValue"], let type = body["meterReadingType"] { row["meterReading"] = ["id":UUID().uuidString,"recordedAt":now,"value":value,"readingType":type] as Row
                    if type as? String == "HOURS", let index = assets.firstIndex(where:{ $0["id"] as? String == asset }) { assets[index]["hours"] = value } }
                if !(issues[asset] ?? []).contains(where:{ $0["id"] as? String == id }) { issues[asset,default:[]].append(row) }
                if let order = body["workOrderId"] as? String { attach([id],to:order) }; return row
            }
            if route[3] == "maintenance" {
                if method == "GET" { return ["records": serviceRecords[asset] ?? [], "importedRecords": [Row](), "schedules":schedules.values.filter { $0["assetId"] as? String == asset }] }
                let id = UUID().uuidString; var row = body
                row["id"] = id; row["assetId"] = asset; row["isActive"] = true; row["cycle"] = 1; row["updatedAt"] = now
                row["tasks"] = serviceTasks(body); schedules[id] = row; return row
            }
        }
        if route.count == 4, route[1] == "maintenance", var schedule = schedules[route[2]], let asset = schedule["assetId"] as? String {
            let id = route[2]; var tasks = schedule["tasks"] as? [Row] ?? []
            guard schedule["cycle"] as? Int == body["cycle"] as? Int else { throw APIError(message:"This occurrence has changed.") }
            if route.last == "complete" {
                schedule["cycle"] = (schedule["cycle"] as? Int ?? 1) + 1
                if schedule["type"] as? String == "ONE_TIME" { schedule["isActive"] = false }
                else if let date = fleetDate(body["performedDate"] as? String), let next = Calendar.current.date(byAdding:.day,value:schedule["intervalDays"] as? Int ?? 1,to:date) { schedule["nextDueDate"] = fleetDay(next) }
                for i in tasks.indices { tasks[i]["issueId"] = nil }
            } else if method == "PATCH" { tasks = serviceTasks(body).map { item in var copy = item; copy["issueId"] = tasks.first { $0["id"] as? String == item["id"] as? String }?["issueId"]; return copy } }
            else {
                let ids = body["taskIds"] as? [String] ?? []
                let indexes = tasks.indices.filter { ids.contains(tasks[$0]["id"] as? String ?? "") }
                guard !indexes.isEmpty, indexes.allSatisfy({ tasks[$0]["issueId"] == nil }) else { throw APIError(message:"Review the remaining service items.") }
                let order = body["workOrderId"] as? String ?? makeOrder(["title":schedule["title"] ?? "Maintenance","assetId":asset])
                for i in indexes { let issueId = UUID().uuidString; var row = tasks[i]; row["id"] = issueId; row["status"] = "IN_PROGRESS"; row["urgency"] = "MEDIUM"; row["createdAt"] = now; row["updatedAt"] = now; issues[asset,default:[]].append(row); tasks[i]["issueId"] = issueId; attach([issueId],to:order) }
                schedule["tasks"] = tasks; schedules[id] = schedule; return ["workOrderId":order]
            }
            schedule["tasks"] = tasks; schedule["updatedAt"] = now; schedules[id] = schedule; return ["success":true]
        }
        return nil
    }
    private func serviceTasks(_ body: Row) -> [Row] { (body["tasks"] as? [Row] ?? []).map { item in var row = item; row["id"] = item["id"] ?? UUID().uuidString; return row } }
}
#endif
