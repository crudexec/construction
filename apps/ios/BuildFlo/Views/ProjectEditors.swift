import SwiftUI

struct OptionalProjectDate: View {
    let title: String
    @Binding var value: String?
    var allowsRemoval = true
    var body: some View {
        if allowsRemoval || value == nil { Toggle("Set \(title.lowercased())", isOn: Binding(get: { value != nil }, set: { value = $0 ? CalendarDay.today : nil })) }
        if value != nil { DatePicker(title, selection: Binding(get: { CalendarDay.date(value) }, set: { value = CalendarDay.string($0) }), displayedComponents: .date) }
    }
}
struct ProjectEditor: View {
    let project: Project?
    let saved: (String) -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProjectDraft
    @State private var busy = false
    @State private var error: String?
    init(project: Project?, saved: @escaping (String) -> Void) { self.project = project; self.saved = saved; _draft = State(initialValue: ProjectDraft(project)) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Project") {
                    TextField("Project name", text: $draft.title).accessibilityIdentifier("projectEditor.title")
                    TextField("Description", text: $draft.description, axis: .vertical).lineLimit(3...8)
                    Picker("Priority", selection: $draft.priority) { ForEach(projectPriorities, id: \.self) { Text(displayName($0)).tag($0) } }
                    if project != nil { Picker("Status", selection: $draft.status) { ForEach(projectStatuses + (draft.status == "CANCELLED" ? ["CANCELLED"] : []), id: \.self) { Text(displayName($0)).tag($0) } } }
                }
                Section("Schedule & budget") {
                    OptionalProjectDate(title: "Start date", value: $draft.startDate)
                    OptionalProjectDate(title: "End date", value: $draft.endDate)
                    TextField("Budget (\(session.user?.company.currency ?? "USD"))", text: $draft.budget).keyboardType(.decimalPad)
                    if let validation = draft.validation { Text(validation).font(.footnote).foregroundStyle(.red) }
                }
                Section("Client") {
                    TextField("Client name", text: $draft.contactName)
                    TextField("Email", text: $draft.contactEmail).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Phone", text: $draft.contactPhone).keyboardType(.phonePad)
                }
                Section("Location") { TextField("Street address", text: $draft.address); TextField("City", text: $draft.city); TextField("State / region", text: $draft.state); TextField("ZIP / postal code", text: $draft.zip) }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(project == nil ? "New project" : "Edit project").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.fontWeight(.semibold).disabled(busy || draft.title.trimmed.isEmpty || draft.validation != nil).accessibilityIdentifier("projectEditor.save") }
                }.interactiveDismissDisabled(busy)
        }
    }
    private func save() async {
        busy = true; error = nil
        do { let p: Project = try await session.api.request(project.map { "api/project/\($0.id)" } ?? "api/project", method: project == nil ? "POST" : "PUT", body: draft.body); saved(p.id); dismiss() }
        catch { self.error = error.localizedDescription }
        busy = false
    }
}
struct ProjectTaskEditor: View {
    let projectId: String
    let task: ProjectTask?
    let saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProjectTaskDraft
    @State private var people: [Person] = []
    @State private var milestones: [ProjectMilestone] = []
    @State private var busy = false
    @State private var error: String?
    @State private var lookupError: String?
    init(projectId: String, task: ProjectTask?, saved: @escaping () -> Void) { self.projectId = projectId; self.task = task; self.saved = saved; _draft = State(initialValue: ProjectTaskDraft(task)) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Task") {
                    TextField("Task name", text: $draft.title).accessibilityIdentifier("taskEditor.title")
                    TextField("Description", text: $draft.description, axis: .vertical).lineLimit(3...8)
                    if task != nil { Picker("Status", selection: $draft.status) { ForEach(projectTaskStatuses, id: \.self) { Text(displayName($0)).tag($0) } }.accessibilityIdentifier("taskEditor.status") }
                    Picker("Priority", selection: $draft.priority) { ForEach(projectPriorities, id: \.self) { Text(displayName($0)).tag($0) } }
                    // The deployed PATCH API can change an existing due date, but cannot clear it.
                    OptionalProjectDate(title: "Due date", value: $draft.dueDate, allowsRemoval: task?.dueDate == nil)
                }
                Section("Assignment") {
                    Picker("Assignee", selection: $draft.assigneeId) {
                        Text("Unassigned").tag("")
                        ForEach(people.compactMap { $0.id }, id: \.self) { id in Text(people.first { $0.id == id }!.fullName).tag(id) }
                        if !draft.assigneeId.isEmpty && !people.contains(where: { $0.id == draft.assigneeId }) { Text(task?.assignee?.fullName ?? "Current assignee").tag(draft.assigneeId) }
                    }
                    Picker("Milestone", selection: $draft.milestoneId) {
                        Text("No milestone").tag(""); ForEach(milestones) { Text($0.title).tag($0.id) }
                        if !draft.milestoneId.isEmpty && !milestones.contains(where: { $0.id == draft.milestoneId }) { Text(task?.milestone?.title ?? "Current milestone").tag(draft.milestoneId) }
                    }
                    if let lookupError { ErrorNotice(message: lookupError) { Task { await loadOptions() } } }
                }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(task == nil ? "New task" : "Edit task").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.fontWeight(.semibold).disabled(busy || draft.title.trimmed.isEmpty).accessibilityIdentifier("taskEditor.save") }
                }.interactiveDismissDisabled(busy).task { await loadOptions() }
        }
    }
    private func loadOptions() async {
        do {
            async let users: [Person] = session.api.request("api/users")
            async let stages: [ProjectMilestone] = session.api.request("api/project/\(projectId)/milestones")
            (people, milestones) = try await (users, stages); lookupError = nil
        } catch { lookupError = "Assignment options couldn't be loaded. Existing selections are preserved. \(error.localizedDescription)" }
    }
    private func save() async {
        busy = true; error = nil
        do { let _: ProjectTask = try await session.api.request(task.map { "api/task/\($0.id)" } ?? "api/project/\(projectId)/tasks", method: task == nil ? "POST" : "PATCH", body: draft.body); saved(); dismiss() }
        catch { self.error = error.localizedDescription }
        busy = false
    }
}
struct ProjectMilestoneEditor: View {
    let projectId: String
    let milestone: ProjectMilestone?
    let saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var description: String
    @State private var status: String
    @State private var targetDate: String?
    @State private var error: String?
    @State private var busy = false
    init(projectId: String, milestone: ProjectMilestone?, saved: @escaping () -> Void) {
        self.projectId = projectId; self.milestone = milestone; self.saved = saved
        _title = State(initialValue: milestone?.title ?? ""); _description = State(initialValue: milestone?.description ?? "")
        _status = State(initialValue: milestone?.status ?? "PENDING"); _targetDate = State(initialValue: milestone?.targetDate)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Milestone") {
                    TextField("Milestone name", text: $title).accessibilityIdentifier("milestoneEditor.title")
                    TextField("Description", text: $description, axis: .vertical).lineLimit(3...8)
                    if milestone != nil { Picker("Status", selection: $status) { ForEach(milestoneStatuses, id: \.self) { Text(displayName($0)).tag($0) } } }
                    OptionalProjectDate(title: "Target date", value: $targetDate)
                }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(milestone == nil ? "New milestone" : "Edit milestone").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.fontWeight(.semibold).disabled(busy || title.trimmed.isEmpty).accessibilityIdentifier("milestoneEditor.save") }
                }.interactiveDismissDisabled(busy)
        }
    }
    private func save() async {
        busy = true; error = nil
        var body: [String: Any] = ["title": title.trimmed, "description": description.trimmed, "targetDate": targetDate as Any? ?? NSNull()]
        if let milestone {
            body["status"] = status
            if milestone.status != status { body["completedDate"] = status == "COMPLETED" ? ISO8601DateFormatter().string(from: Date()) as Any : NSNull() }
        }
        do { let _: ProjectMilestone = try await session.api.request(milestone.map { "api/milestones/\($0.id)" } ?? "api/project/\(projectId)/milestones", method: milestone == nil ? "POST" : "PATCH", body: body); saved(); dismiss() }
        catch { self.error = error.localizedDescription }
        busy = false
    }
}
