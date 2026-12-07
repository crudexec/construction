import Foundation

let projectStatuses = ["ACTIVE", "COMPLETED", "ARCHIVED"]
let projectPriorities = ["LOW", "MEDIUM", "HIGH", "URGENT"]
let projectTaskStatuses = ["TODO", "IN_PROGRESS", "OVERDUE", "COMPLETED", "CANCELLED"]
let milestoneStatuses = ["PENDING", "IN_PROGRESS", "COMPLETED", "OVERDUE"]

struct ProjectMetrics: Codable { var totalBudget: Double?; var totalExpenses: Double?; var completedTasks: Int?; var totalTasks: Int?; var progress: Int? }
struct ProjectActivity: Codable, Identifiable { let id: String; let description: String; var createdAt: String?; var user: Person? }
struct Project: Codable, Identifiable {
    let id: String
    var title: String
    var status: String
    var priority: String
    var projectNumber: String?
    var description: String?
    var contactName: String?
    var contactEmail: String?
    var contactPhone: String?
    var projectAddress: String?
    var projectCity: String?
    var projectState: String?
    var projectZipCode: String?
    var budget: Double?
    var startDate: String?
    var endDate: String?
    var owner: Person?
    var assignedUsers: [Person]?
    var metrics: ProjectMetrics?
    var tasks: [ProjectTask]?
    var projectMilestones: [ProjectMilestone]?
    var activities: [ProjectActivity]?
    var location: String { [projectCity, projectState].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ") }
}
struct ProjectTask: Codable, Identifiable {
    let id: String
    var title: String
    var description: String?
    var status: String
    var priority: String?
    var dueDate: String?
    var completedAt: String?
    var assigneeId: String?
    var assignee: Person?
    var categoryId: String?
    var category: NamedRecord?
    var milestoneId: String?
    var milestone: NamedRecord?
    var isOpen: Bool { status != "COMPLETED" && status != "CANCELLED" }
    var isOverdue: Bool { isOpen && dueDate.map { String($0.prefix(10)) < CalendarDay.today } == true }
}
struct ProjectMilestone: Codable, Identifiable {
    let id: String
    var title: String
    var description: String?
    var targetDate: String?
    var completedDate: String?
    var status: String
    var responsibleUser: Person?
    var checklistItems: [MilestoneChecklistItem]?
}
struct MilestoneChecklistItem: Codable, Identifiable { let id: String; var title: String; var status: String }
struct TaskComment: Codable, Identifiable { let id: String; let content: String; var createdAt: String?; var author: Person?; var replies: [TaskComment]? }
struct SuccessResponse: Decodable { var success: Bool? }

enum CalendarDay {
    static var formatter: DateFormatter { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"; return f }
    static var today: String { formatter.string(from: Date()) }
    static func date(_ value: String?) -> Date { value.flatMap { formatter.date(from: String($0.prefix(10))) } ?? Date() }
    static func string(_ value: Date) -> String { formatter.string(from: value) }
}
struct ProjectDraft {
    var title = "", description = "", contactName = "", contactEmail = "", contactPhone = "", address = "", city = "", state = "", zip = "", budget = ""
    var priority = "MEDIUM", status = "ACTIVE"
    var startDate: String?, endDate: String?
    init(_ project: Project? = nil) {
        guard let p = project else { return }
        title = p.title; description = p.description ?? ""; contactName = p.contactName ?? ""; contactEmail = p.contactEmail ?? ""; contactPhone = p.contactPhone ?? ""
        address = p.projectAddress ?? ""; city = p.projectCity ?? ""; state = p.projectState ?? ""; zip = p.projectZipCode ?? ""
        budget = p.budget.map { String($0) } ?? ""; priority = p.priority; status = p.status; startDate = p.startDate; endDate = p.endDate
    }
    var validation: String? {
        if !budget.trimmed.isEmpty && (Double(budget) == nil || !(Double(budget)!.isFinite) || Double(budget)! < 0) { return "Enter a valid, nonnegative budget." }
        if let startDate, let endDate, String(startDate.prefix(10)) > String(endDate.prefix(10)) { return "The end date must be on or after the start date." }
        return nil
    }
    var body: [String: Any] {
        var body: [String: Any] = ["title": title.trimmed, "priority": priority, "status": status]
        for (key, value) in ["description": description, "contactName": contactName, "contactEmail": contactEmail, "contactPhone": contactPhone, "projectAddress": address, "projectCity": city, "projectState": state, "projectZipCode": zip] { body[key] = value.trimmed }
        body["budget"] = budget.trimmed.isEmpty ? NSNull() : budget as Any
        body["startDate"] = startDate as Any? ?? NSNull(); body["endDate"] = endDate as Any? ?? NSNull()
        return body
    }
}
struct ProjectTaskDraft {
    var title = "", description = "", priority = "MEDIUM", status = "TODO", assigneeId = "", milestoneId = ""
    var dueDate: String?
    private var categoryId: String?
    private var completedAt: String?
    private var originalStatus: String?
    init(_ task: ProjectTask? = nil) {
        guard let task else { return }
        title = task.title; description = task.description ?? ""; priority = task.priority ?? "MEDIUM"; status = task.status
        dueDate = task.dueDate; assigneeId = task.assigneeId ?? task.assignee?.id ?? ""; milestoneId = task.milestoneId ?? task.milestone?.id ?? ""
        categoryId = task.categoryId ?? task.category?.id; completedAt = task.completedAt; originalStatus = task.status
    }
    var body: [String: Any] {
        var result: [String: Any] = ["title": title.trimmed, "description": description.trimmed, "priority": priority, "status": status, "assigneeId": assigneeId, "milestoneId": milestoneId]
        result["dueDate"] = dueDate as Any? ?? NSNull()
        // PATCH currently clears omitted category/assignee/completion fields. Preserve unrelated data.
        result["categoryId"] = categoryId as Any? ?? NSNull()
        if originalStatus == status, let completedAt { result["completedAt"] = completedAt }
        return result
    }
}
