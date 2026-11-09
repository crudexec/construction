import SwiftUI

struct ProjectTasksView: View {
    let projectId: String
    @EnvironmentObject private var session: SessionStore
    @State private var tasks: [ProjectTask] = []
    @State private var search = ""
    @State private var filter = "open"
    @State private var loaded = false
    @State private var adding = false
    @State private var error: String?
    private var filtered: [ProjectTask] {
        tasks.filter { task in
            (filter == "all" || (filter == "open" && task.isOpen) || task.status == filter) && (search.trimmed.isEmpty || task.title.localizedCaseInsensitiveContains(search.trimmed))
        }
    }
    var body: some View {
        List {
            Section { Picker("Show", selection: $filter) { Text("Open tasks").tag("open"); Text("All tasks").tag("all"); ForEach(projectTaskStatuses, id: \.self) { Text(displayName($0)).tag($0) } } }
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            ForEach(filtered) { task in
                NavigationLink { ProjectTaskDetailView(projectId: projectId, taskId: task.id) } label: { ProjectTaskRow(task: task) }.accessibilityIdentifier("projectTask.\(task.id)")
            }
            if !loaded && error == nil { ProgressView("Loading tasks…") }
            if loaded && filtered.isEmpty && error == nil { ContentUnavailableView("No matching tasks", systemImage: "checklist", description: Text("Add a task or choose a different filter.")) }
        }.listStyle(.insetGrouped).navigationTitle("Tasks").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Search tasks")
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add task") }
            .task(id: session.revision) { await load() }.refreshable { await load() }
            .sheet(isPresented: $adding) { ProjectTaskEditor(projectId: projectId, task: nil) { filter = "open"; search = ""; session.revision += 1 } }
    }
    private func load() async { do { let result: [ProjectTask] = try await session.api.request("api/project/\(projectId)/tasks"); try Task.checkCancellation(); tasks = result; loaded = true; error = nil } catch { if !Task.isCancelled { self.error = error.localizedDescription } } }
}
struct ProjectTaskRow: View {
    let task: ProjectTask
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(task.title).font(.headline).fixedSize(horizontal: false, vertical: true)
            StatusLabel(status: task.status, title: task.status == "TODO" ? "To do" : nil)
            if let person = task.assignee { Text(person.fullName).font(.subheadline).foregroundStyle(.secondary) }
            if let date = task.dueDate { Label("\(task.isOverdue ? "Overdue · " : "Due ")\(calendarDateLabel(date))", systemImage: "calendar").font(.caption).foregroundStyle(task.isOverdue ? .red : .secondary) }
        }.padding(.vertical, 6)
    }
}
struct ProjectTaskDetailView: View {
    let projectId: String
    let taskId: String
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var task: ProjectTask?
    @State private var comments: [TaskComment] = []
    @State private var error: String?
    @State private var commentError: String?
    @State private var replyTo: TaskComment?
    @State private var editing = false
    @State private var composing = false
    @State private var deleting = false
    @State private var busy = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if let task {
                Section {
                    ProjectTaskRow(task: task)
                    if let description = task.description, !description.isEmpty { Text(description).font(.subheadline).textSelection(.enabled) }
                    DetailLine(title: "Priority", value: displayName(task.priority ?? "MEDIUM"))
                    if let title = task.milestone?.title { DetailLine(title: "Milestone", value: title) }
                    Button { Task { await toggleCompletion(task) } } label: { Label(task.status == "COMPLETED" ? "Reopen task" : "Mark complete", systemImage: task.status == "COMPLETED" ? "arrow.uturn.backward" : "checkmark.circle") }.disabled(busy).accessibilityIdentifier("task.complete")
                }
                Section {
                    Button { replyTo = nil; composing = true } label: { Label("Add comment", systemImage: "bubble.left.and.text.bubble.right") }.accessibilityIdentifier("task.addComment")
                    if let commentError { ErrorNotice(message: commentError) { Task { await loadComments() } } }
                    if comments.isEmpty && commentError == nil { Text("No comments yet. Keep your team updated here.").foregroundStyle(.secondary).font(.subheadline) }
                    ForEach(comments) { comment in
                        VStack(alignment: .leading, spacing: 10) {
                            TaskCommentRow(comment: comment)
                            ForEach(comment.replies ?? []) { reply in TaskCommentRow(comment: reply).padding(.leading, 16) }
                            Button("Reply") { replyTo = comment; composing = true }.font(.subheadline).frame(minHeight: 44)
                        }.padding(.vertical, 4)
                    }
                } header: { Text("Team comments") }
                Section { Button("Delete task", role: .destructive) { deleting = true }.disabled(busy) }
            } else if error == nil { ProgressView("Loading task…") }
        }.listStyle(.insetGrouped).navigationTitle("Task").navigationBarTitleDisplayMode(.inline)
            .toolbar { if task != nil { Button("Edit") { editing = true }.disabled(busy).accessibilityLabel("Edit task") } }
            .task(id: session.revision) { await load() }.refreshable { await load() }
            .sheet(isPresented: $editing) { if let task { ProjectTaskEditor(projectId: projectId, task: task) { session.revision += 1 } } }
            .sheet(isPresented: $composing) { TaskCommentComposer(taskId: taskId, parent: replyTo) { session.revision += 1 } }
            .confirmationDialog("Delete this task?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete task", role: .destructive) { Task { await delete() } } } message: { Text("This also removes its comments and cannot be undone.") }
    }
    private func load() async {
        do { let result: ProjectTask = try await session.api.request("api/task/\(taskId)"); try Task.checkCancellation(); task = result; error = nil; await loadComments() }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
    private func loadComments() async { do { comments = try await session.api.request("api/task/\(taskId)/comments"); commentError = nil } catch { if !Task.isCancelled { commentError = error.localizedDescription } } }
    private func toggleCompletion(_ task: ProjectTask) async {
        busy = true
        var draft = ProjectTaskDraft(task); draft.status = task.status == "COMPLETED" ? "TODO" : "COMPLETED"
        do { let _: ProjectTask = try await session.api.request("api/task/\(task.id)", method: "PATCH", body: draft.body); session.revision += 1 }
        catch { self.error = error.localizedDescription }
        busy = false
    }
    private func delete() async {
        busy = true
        do { let _: SuccessResponse = try await session.api.request("api/task/\(taskId)", method: "DELETE"); session.revision += 1; dismiss() }
        catch { self.error = error.localizedDescription }
        busy = false
    }
}
private struct TaskCommentRow: View {
    let comment: TaskComment
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(comment.author?.fullName ?? "Team member").font(.subheadline.weight(.semibold))
            Text(comment.content).font(.body).textSelection(.enabled)
            Text(dateLabel(comment.createdAt)).font(.caption).foregroundStyle(.secondary)
        }
    }
}
struct TaskCommentComposer: View {
    let taskId: String
    let parent: TaskComment?
    let saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var content = ""
    @State private var busy = false
    @State private var error: String?
    @FocusState private var focused: Bool
    var body: some View {
        NavigationStack {
            Form {
                if let parent { Section("Replying to \(parent.author?.fullName ?? "comment")") { Text(parent.content).font(.subheadline).foregroundStyle(.secondary).lineLimit(3) } }
                Section("Comment") { TextEditor(text: $content).frame(minHeight: 140).focused($focused).accessibilityLabel("Comment").accessibilityIdentifier("taskComment.content") }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(parent == nil ? "Add comment" : "Reply").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Posting…" : "Post") { Task { await post() } }.disabled(busy || content.trimmed.isEmpty).accessibilityIdentifier("taskComment.post") }
                }.interactiveDismissDisabled(busy).onAppear { focused = true }
        }
    }
    private func post() async {
        busy = true; error = nil
        var body: [String: Any] = ["content": content.trimmed]; if let parent { body["parentId"] = parent.id }
        do { let _: TaskComment = try await session.api.request("api/task/\(taskId)/comments", method: "POST", body: body); saved(); dismiss() }
        catch { self.error = error.localizedDescription }
        busy = false
    }
}
struct ProjectMilestonesView: View {
    let projectId: String
    @EnvironmentObject private var session: SessionStore
    @State private var milestones: [ProjectMilestone] = []
    @State private var loaded = false
    @State private var adding = false
    @State private var editing: ProjectMilestone?
    @State private var error: String?
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            ForEach(milestones) { item in
                Section {
                    Button { editing = item } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title).font(.headline).foregroundStyle(.primary)
                            StatusLabel(status: item.status)
                            if let date = item.targetDate { Label(calendarDateLabel(date), systemImage: "calendar").font(.caption).foregroundStyle(.secondary) }
                            if let description = item.description, !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(.secondary) }
                        }.padding(.vertical, 6)
                    }.accessibilityHint("Edit milestone")
                    ForEach(item.checklistItems ?? []) { check in Label(check.title, systemImage: check.status == "COMPLETED" ? "checkmark.circle" : "circle").font(.subheadline).accessibilityValue(displayName(check.status)) }
                }
            }
            if !loaded && error == nil { ProgressView("Loading milestones…") }
            if loaded && milestones.isEmpty && error == nil { ContentUnavailableView("No milestones yet", systemImage: "flag", description: Text("Add a milestone to mark a key stage of this project.")) }
        }.listStyle(.insetGrouped).navigationTitle("Milestones").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add milestone") }
            .task(id: session.revision) { await load() }.refreshable { await load() }
            .sheet(isPresented: $adding) { ProjectMilestoneEditor(projectId: projectId, milestone: nil) { session.revision += 1 } }
            .sheet(item: $editing) { item in ProjectMilestoneEditor(projectId: projectId, milestone: item) { session.revision += 1 } }
    }
    private func load() async { do { let result: [ProjectMilestone] = try await session.api.request("api/project/\(projectId)/milestones"); try Task.checkCancellation(); milestones = result; loaded = true; error = nil } catch { if !Task.isCancelled { self.error = error.localizedDescription } } }
}
