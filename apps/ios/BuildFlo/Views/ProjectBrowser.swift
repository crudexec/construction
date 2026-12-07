import SwiftUI

struct ProjectBrowser: View {
    @EnvironmentObject private var session: SessionStore
    @State private var projects: [Project] = []
    @State private var selected: String? = CommandLine.arguments.contains("--demo-project-detail") ? "demo-project-riverside" : nil
    @State private var search = ""
    @State private var status = ""
    @State private var loading = false
    @State private var loaded = false
    @State private var showCreate = false
    @State private var showAccount = false
    @State private var error: String?
    private var filtered: [Project] {
        projects.filter { p in
            (status.isEmpty || p.status == status) && (search.trimmed.isEmpty || [p.title, p.projectNumber ?? "", p.contactName ?? "", p.location].joined(separator: " ").localizedCaseInsensitiveContains(search.trimmed))
        }
    }
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                Section {
                    if session.isDemo { Label("Demo projects · sample data", systemImage: "testtube.2").font(.caption).foregroundStyle(.secondary) }
                    if loaded { Text("\(filtered.count) \(filtered.count == 1 ? "project" : "projects")").font(.subheadline.weight(.semibold)) }
                    if !status.isEmpty { Text("Showing \(displayName(status).lowercased()) projects").font(.caption).foregroundStyle(.secondary) }
                }
                if let error { ErrorNotice(message: error) { Task { await load() } } }
                ForEach(filtered) { project in
                    NavigationLink(value: project.id) { ProjectRow(project: project) }.accessibilityIdentifier("project.\(project.id)")
                }
                if loading { ProgressView("Loading projects…") }
                if loaded && filtered.isEmpty && !loading && error == nil {
                    ContentUnavailableView("No projects found", systemImage: "building.2.crop.circle", description: Text("Try another search or create a project to organize your team's work."))
                    if !search.isEmpty || !status.isEmpty { Button("Reset search and filters") { search = ""; status = "" } }
                }
            }.listStyle(.insetGrouped).navigationTitle("Projects")
                .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Project, client or location")
                .navigationSplitViewColumnWidth(min: 310, ideal: 390, max: 480)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button { showAccount = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("Account") }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Menu {
                            Picker("Status", selection: $status) { Text("All projects").tag(""); ForEach(projectStatuses, id: \.self) { Text(displayName($0)).tag($0) } }
                        } label: { Image(systemName: status.isEmpty ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }.accessibilityLabel("Filter projects")
                        Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add project")
                    }
                }.refreshable { await load() }
        } detail: {
            NavigationStack {
                if let selected {
                    if session.isDemo && CommandLine.arguments.contains("--demo-gantt") { ProjectGanttView(projectId: selected).id(selected) }
                    else { ProjectDetailView(projectId: selected).id(selected) }
                }
                else { ContentUnavailableView("Keep work moving", systemImage: "building.2.crop.circle", description: Text("Select a project to see its tasks, milestones and recent activity.")) }
            }
        }.navigationSplitViewStyle(.balanced)
            .task(id: session.revision) { await load() }
            .sheet(isPresented: $showCreate) { ProjectEditor(project: nil) { id in selected = id; session.revision += 1 } }
            .sheet(isPresented: $showAccount) { AccountView() }
    }
    private func load() async {
        loading = true; error = nil
        do { let result: [Project] = try await session.api.request("api/project"); try Task.checkCancellation(); projects = result; loaded = true }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
}
struct ProjectRow: View {
    let project: Project
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "building.2").font(.title2).foregroundStyle(.tint).frame(width: 32).padding(.top, 4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(project.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                if !project.location.isEmpty { Text(project.location).font(.subheadline).foregroundStyle(.secondary) }
                StatusLabel(status: project.status)
                if let total = project.metrics?.totalTasks, total > 0 { Text("\(project.metrics?.completedTasks ?? 0) of \(total) tasks complete").font(.caption).foregroundStyle(.secondary) }
                if let date = project.endDate { Label("Due \(calendarDateLabel(date))", systemImage: "calendar").font(.caption).foregroundStyle(.secondary) }
            }
        }.padding(.vertical, 6)
    }
}

struct ProjectDetailView: View {
    let projectId: String
    @EnvironmentObject private var session: SessionStore
    @State private var project: Project?
    @State private var error: String?
    @State private var editing = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if let p = project {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(p.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        StatusLabel(status: p.status)
                        if let description = p.description, !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled) }
                    }.padding(.vertical, 6)
                }
                Section("Work") {
                    NavigationLink { ProjectTasksView(projectId: p.id) } label: {
                        LabeledContent { Text("\(p.metrics?.completedTasks ?? 0) / \(p.metrics?.totalTasks ?? 0)").foregroundStyle(.secondary) } label: { Label("Tasks", systemImage: "checklist") }
                    }.accessibilityIdentifier("project.tasks")
                    NavigationLink { ProjectGanttView(projectId: p.id) } label: { Label("Gantt chart", systemImage: "chart.bar.xaxis") }.accessibilityIdentifier("project.gantt")
                    NavigationLink { ProjectMilestonesView(projectId: p.id) } label: { Label("Milestones", systemImage: "flag") }.accessibilityIdentifier("project.milestones")
                    let overdue = (p.tasks ?? []).filter(\.isOverdue)
                    if !overdue.isEmpty { Label("\(overdue.count) overdue \(overdue.count == 1 ? "task" : "tasks")", systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.red) }
                }
                Section("Project details") {
                    DetailLine(title: "Owner", value: p.owner?.fullName)
                    DetailLine(title: "Priority", value: displayName(p.priority))
                    DetailLine(title: "Start", value: calendarDateLabel(p.startDate))
                    DetailLine(title: "Due", value: calendarDateLabel(p.endDate))
                    if let number = p.projectNumber { DetailLine(title: "Project number", value: number) }
                    if !p.location.isEmpty || p.projectAddress?.isEmpty == false { DetailLine(title: "Location", value: [p.projectAddress, p.location, p.projectZipCode].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")) }
                }
                if let team = p.assignedUsers, !team.isEmpty {
                    Section("Team") { ForEach(team.indices, id: \.self) { Text(team[$0].fullName) } }
                }
                if p.contactName?.isEmpty == false || p.contactEmail?.isEmpty == false || p.contactPhone?.isEmpty == false {
                    Section("Client") { DetailLine(title: "Name", value: p.contactName); DetailLine(title: "Email", value: p.contactEmail); DetailLine(title: "Phone", value: p.contactPhone) }
                }
                Section("Budget") {
                    if let budget = p.budget { LabeledContent("Project budget", value: money(budget)) }
                    if let expenses = p.metrics?.totalExpenses { LabeledContent("Expenses", value: money(expenses)) }
                    if p.budget == nil { Text("No project budget set").foregroundStyle(.secondary) }
                }
                if let activities = p.activities, !activities.isEmpty {
                    Section("Recent activity") {
                        ForEach(activities.prefix(10)) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.description).font(.subheadline)
                                Text([item.user?.fullName, dateLabel(item.createdAt)].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 4)
                        }
                    }
                }
                if !session.isDemo {
                    Section { Link(destination: session.api.baseURL.appendingPathComponent("dashboard/projects/\(p.id)")) { Label("Open project on the web", systemImage: "arrow.up.right.square") } } footer: { Text("Manage detailed budgets, documents and advanced scheduling on the web.") }
                }
            } else if error == nil { ProgressView("Loading project…") }
        }.listStyle(.insetGrouped).navigationTitle("Overview").navigationBarTitleDisplayMode(.inline)
            .toolbar { if project != nil { Button("Edit") { editing = true }.accessibilityLabel("Edit project") } }
            .task(id: session.revision) { await load() }.refreshable { await load() }
            .sheet(isPresented: $editing) { if let project { ProjectEditor(project: project) { _ in session.revision += 1 } } }
    }
    private func money(_ value: Double) -> String { value.formatted(.currency(code: session.user?.company.currency ?? "USD")) }
    private func load() async { do { let result: Project = try await session.api.request("api/project/\(projectId)"); try Task.checkCancellation(); project = result; error = nil } catch { if !Task.isCancelled { self.error = error.localizedDescription } } }
}
