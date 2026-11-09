#if DEBUG
import Foundation

@MainActor final class DemoProjects {
    private let person: [String: Any] = ["id": "demo", "firstName": "Alex", "lastName": "Morgan"]
    private var projects: [[String: Any]] = [
        ["id": "demo-project-riverside", "title": "Riverside Community Center", "status": "ACTIVE", "priority": "HIGH", "projectNumber": "PR-026", "description": "A new gathering place for the Riverside neighborhood. Coordinate site preparation, structure and final handover.", "projectCity": "Everett", "projectState": "WA", "contactName": "Jordan Lee", "budget": 850000, "startDate": "2026-10-01", "endDate": "2027-03-31"],
        ["id": "demo-project-market", "title": "Market Street Renovation", "status": "ACTIVE", "priority": "MEDIUM", "projectCity": "Seattle", "projectState": "WA", "endDate": "2026-12-18"],
        ["id": "demo-project-yard", "title": "North Yard Improvements", "status": "COMPLETED", "priority": "LOW", "projectCity": "Everett", "projectState": "WA"]
    ]
    private var tasks: [[String: Any]] = [
        ["id": "demo-task-site", "cardId": "demo-project-riverside", "title": "Confirm site access", "description": "Review the delivery route and gate access with the site team.", "status": "IN_PROGRESS", "priority": "HIGH", "assigneeId": "demo", "categoryId": "demo-category", "dueDate": "2026-11-12", "milestoneId": "demo-milestone-site"],
        ["id": "demo-task-survey", "cardId": "demo-project-riverside", "title": "Review survey drawings", "status": "TODO", "priority": "MEDIUM", "dueDate": "2026-11-14"],
        ["id": "demo-task-permit", "cardId": "demo-project-riverside", "title": "Submit permit application", "status": "COMPLETED", "priority": "HIGH", "completedAt": "2026-11-01T12:00:00Z"]
    ]
    private var milestones: [[String: Any]] = [
        ["id": "demo-milestone-site", "projectId": "demo-project-riverside", "title": "Site ready for construction", "description": "Access, utilities and safety checks complete.", "status": "IN_PROGRESS", "targetDate": "2026-11-20"],
        ["id": "demo-milestone-handover", "projectId": "demo-project-riverside", "title": "Client handover", "status": "PENDING", "targetDate": "2027-03-31"]
    ]
    private var comments: [String: [[String: Any]]] = ["demo-task-site": [["id": "demo-comment", "content": "Delivery access is confirmed for the north gate.", "author": ["firstName": "Alex", "lastName": "Morgan"], "createdAt": "2026-11-08T10:00:00Z"]]]
    private func expandedTask(_ task: [String: Any]) -> [String: Any] {
        var value = task
        if value["assigneeId"] as? String == "demo" { value["assignee"] = person } else { value["assignee"] = NSNull() }
        value["milestone"] = milestones.first { $0["id"] as? String == task["milestoneId"] as? String }
        return value
    }
    private func expandedProject(_ project: [String: Any]) -> [String: Any] {
        var value = project
        let owned = tasks.filter { $0["cardId"] as? String == project["id"] as? String }
        let done = owned.filter { $0["status"] as? String == "COMPLETED" }.count
        value["owner"] = person; value["assignedUsers"] = [person]; value["tasks"] = owned.map(expandedTask)
        value["metrics"] = ["totalTasks": owned.count, "completedTasks": done, "progress": owned.isEmpty ? 0 : done * 100 / owned.count, "totalExpenses": 42500]
        value["activities"] = [["id": "demo-activity", "description": "Project schedule reviewed with the site team", "createdAt": "2026-11-08T10:00:00Z", "user": person]]
        return value
    }
    func respond(_ path: String, method: String, body: [String: Any]?) throws -> Data {
        let parts = path.split(separator: "/").map(String.init)
        var output: Any
        if path == "api/users" { output = [person] }
        else if path == "api/project" {
            if method == "POST" { var p = body ?? [:]; p["id"] = UUID().uuidString; p["status"] = "ACTIVE"; if let b = p["budget"] as? String { p["budget"] = Double(b) }; projects.insert(p, at: 0); output = expandedProject(p) }
            else { output = projects.map(expandedProject) }
        } else if parts.count >= 3 && parts[1] == "project" {
            guard let index = projects.firstIndex(where: { $0["id"] as? String == parts[2] }) else { throw APIError(message: "Demo project not found.") }
            let id = parts[2]
            if parts.count == 3 {
                if method == "PUT" { projects[index].merge(body ?? [:]) { _, new in new }; if let b = projects[index]["budget"] as? String { projects[index]["budget"] = Double(b) } }
                output = expandedProject(projects[index])
            } else if parts[3] == "schedule" {
                output = ["activities": id == "demo-project-riverside" ? [
                    ["id": "demo-schedule-site", "activityId": "SITE-010", "name": "Site preparation", "status": "COMPLETED", "percentComplete": 100, "plannedStart": "2026-10-02", "plannedFinish": "2026-10-16", "actualStart": "2026-10-02", "actualFinish": "2026-10-15", "isCritical": false],
                    ["id": "demo-schedule-foundation", "activityId": "STR-020", "name": "Foundations & groundworks", "status": "IN_PROGRESS", "percentComplete": 45, "plannedStart": "2026-10-19", "plannedFinish": "2026-11-20", "isCritical": true],
                    ["id": "demo-schedule-frame", "activityId": "STR-030", "name": "Structural frame", "status": "NOT_STARTED", "percentComplete": 0, "plannedStart": "2026-11-23", "plannedFinish": "2026-12-18", "isCritical": false]
                ] as [[String: Any]] : []]
            } else if parts[3] == "tasks" {
                if method == "POST" { var t = body ?? [:]; t["id"] = UUID().uuidString; t["status"] = "TODO"; t["cardId"] = id; tasks.insert(t, at: 0); output = expandedTask(t) }
                else { output = tasks.filter { $0["cardId"] as? String == id }.map(expandedTask) }
            } else if parts[3] == "milestones" {
                if method == "POST" { var m = body ?? [:]; m["id"] = UUID().uuidString; m["status"] = "PENDING"; m["projectId"] = id; milestones.append(m); output = m }
                else { output = milestones.filter { $0["projectId"] as? String == id } }
            } else { throw APIError(message: "This project tool is available on the web.") }
        } else if parts.count >= 3 && parts[1] == "task" {
            guard let index = tasks.firstIndex(where: { $0["id"] as? String == parts[2] }) else { throw APIError(message: "Demo task not found.") }
            let id = parts[2]
            if parts.count == 3 {
                if method == "DELETE" { tasks.remove(at: index); comments[id] = nil; output = ["success": true] }
                else { if method == "PATCH" { tasks[index].merge(body ?? [:]) { _, new in new } }; output = expandedTask(tasks[index]) }
            } else if parts[3] == "comments" {
                if method == "POST" {
                    var c = body ?? [:]; c["id"] = UUID().uuidString; c["author"] = person; c["createdAt"] = ISO8601DateFormatter().string(from: Date())
                    if let parent = body?["parentId"] as? String, let ci = comments[id]?.firstIndex(where: { $0["id"] as? String == parent }) { var replies = comments[id]![ci]["replies"] as? [[String: Any]] ?? []; replies.append(c); comments[id]![ci]["replies"] = replies }
                    else { comments[id, default: []].append(c) }; output = c
                } else { output = comments[id] ?? [] }
            } else { throw APIError(message: "This task tool is available on the web.") }
        } else if parts.count == 3 && parts[1] == "milestones" {
            guard let index = milestones.firstIndex(where: { $0["id"] as? String == parts[2] }) else { throw APIError(message: "Demo milestone not found.") }
            if method == "PATCH" { milestones[index].merge(body ?? [:]) { _, new in new } }; output = milestones[index]
        } else { throw APIError(message: "Demo route not found.") }
        return try JSONSerialization.data(withJSONObject: output)
    }
}
#endif
