import SwiftUI

struct FleetMaintenance: View {
    let asset: Asset
    @EnvironmentObject private var session: SessionStore
    @State private var rows: [FleetSchedule] = []
    @State private var targets: [OrderTarget] = []
    @State private var create = false
    @State private var loaded = false
    @State private var editing: FleetSchedule?
    @State private var completing: FleetSchedule?
    @State private var error: String?
    @State private var busy = false
    @State private var performed = Date()
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if !loaded { ProgressView() }
            if loaded && rows.isEmpty { Text("No maintenance schedules").foregroundStyle(.secondary) }
            ForEach(rows) { schedule in Section(schedule.title) {
                DetailLine(title: "Due", value: String(schedule.nextDueDate.prefix(10)))
                if let days = schedule.intervalDays { Text("Every \(days) days").font(.subheadline) }
                if schedule.isActive {
                    ApplyServiceItems(schedule: schedule, targets: targets) { await load(); session.revision += 1 }
                    Button("Edit service items") { editing = schedule }
                    Button("Mark service performed") { performed = Date(); completing = schedule }
                } else { Text("Service performed") }
            } }
        }.navigationTitle("Maintenance").navigationBarTitleDisplayMode(.inline)
        .task { await load() }.refreshable { await load() }
        .toolbar { Button { create = true } label: { Label("New schedule", systemImage: "plus") } }
        .sheet(isPresented: $create) { ScheduleForm(asset: asset, schedule: nil) { Task { await load() } } }
        .sheet(item: $editing) { schedule in ScheduleForm(asset: asset, schedule: schedule) { Task { await load() } } }
        .sheet(item: $completing) { schedule in NavigationStack { Form {
            Text(schedule.title); DatePicker("Performed on", selection: $performed, in: ...Date(), displayedComponents: .date)
            if let days = schedule.intervalDays { Text("The next service will be due \(days) days after this date.") }
            Button("Record completed service") { Task { busy = true; defer { busy = false }
                do { try await session.api.change("api/maintenance/\(schedule.id)/complete","POST",["performedDate":fleetDay(performed) + "T12:00:00Z","cycle":schedule.cycle]); completing = nil; await load(); session.revision += 1 }
                catch { completing = nil; await load(); self.error = error.localizedDescription }
            } }
        }.disabled(busy).navigationTitle("Service performed").toolbar { Button("Cancel") { completing = nil }.disabled(busy) } } }
    }
    private func load() async { do {
        let page: MaintenancePage = try await session.api.request("api/assets/\(asset.id)/maintenance")
        rows = page.schedules; targets = try await session.api.orderTargets(asset.id); error = nil
    } catch { self.error = error.localizedDescription }; loaded = true }
}
private struct ApplyServiceItems: View {
    let schedule: FleetSchedule, targets: [OrderTarget], saved: () async -> Void
    @EnvironmentObject private var session: SessionStore
    @State private var selection = Set<String>()
    @State private var target = ""
    @State private var busy = false
    @State private var error: String?
    @State private var orderId: String?
    var body: some View {
        ForEach(schedule.tasks) { item in Toggle(isOn: Binding(get: { selection.contains(item.id) || item.issueId != nil }, set: { if $0 { selection.insert(item.id) } else { selection.remove(item.id) } })) {
            VStack(alignment: .leading) { Text(item.title); if let notes = item.description { Text(notes).font(.caption) }; if item.issueId != nil { Text("Already added this service").font(.caption).foregroundStyle(.secondary) } }
        }.disabled(item.issueId != nil || busy).accessibilityIdentifier("service.item.\(item.id)") }
        Picker("Work order", selection: $target) { Text("New work order").tag(""); ForEach(targets) { Text($0.title).tag($0.id) } }
        Button("Add selected items (\(selection.count))") { Task {
            busy = true; defer { busy = false }
            do { struct Result: Decodable { let workOrderId: String }
                let result: Result = try await session.api.request("api/maintenance/\(schedule.id)/template",method:"POST",body:["taskIds":Array(selection),"workOrderId":target.isEmpty ? NSNull() as Any : target,"cycle":schedule.cycle,"version":schedule.updatedAt])
                selection.removeAll(); orderId = result.workOrderId; error = nil; await saved()
            } catch { self.error = error.localizedDescription; await saved() }
        } }.disabled(selection.isEmpty || busy)
        if let orderId { NavigationLink("Open work order") { OrderDetail(id: orderId) } }
        if let error { ErrorNotice(message: error) }
        Color.clear.frame(height: 0).listRowInsets(EdgeInsets()).onChange(of: schedule.updatedAt) { _,_ in selection.formIntersection(schedule.tasks.filter { $0.issueId == nil }.map(\.id)) }
    }
}
private struct TaskDraft: Identifiable {
    let id = UUID()
    var existing: String?, title = "", notes = ""
    var fields: [String:String] { var body = ["title":title.trimmed,"description":notes.trimmed]; body["id"] = existing; return body }
}
private struct ScheduleForm: View {
    let asset: Asset, schedule: FleetSchedule?, saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var recurring = true
    @State private var days = "30"
    @State private var due = Date()
    @State private var tasks: [TaskDraft]
    @State private var error: String?
    @State private var busy = false
    init(asset: Asset, schedule: FleetSchedule?, saved: @escaping () -> Void) {
        self.asset = asset; self.schedule = schedule; self.saved = saved
        _tasks = State(initialValue: schedule?.tasks.map { TaskDraft(existing:$0.id,title:$0.title,notes:$0.description ?? "") } ?? [TaskDraft()])
    }
    var body: some View {
        NavigationStack { Form {
            if schedule == nil { Section("Schedule") {
                TextField("Schedule title", text: $title); Toggle("Recurring", isOn: $recurring)
                if recurring { LabeledContent("Interval in days") { TextField("Days",text:$days).keyboardType(.numberPad).multilineTextAlignment(.trailing) } }
                DatePicker("Next due",selection:$due,displayedComponents:.date)
            } }
            Section("Service items") { ForEach($tasks) { $item in VStack(alignment:.leading) {
                TextField("Item title",text:$item.title); TextField("Instructions",text:$item.notes,axis:.vertical).font(.subheadline)
            } }.onDelete { tasks.remove(atOffsets:$0) }.onMove { tasks.move(fromOffsets:$0,toOffset:$1) }
                Button("Add service item") { tasks.append(TaskDraft()) }
            }
            if let error { ErrorNotice(message:error) }
        }.disabled(busy).navigationTitle(schedule?.title ?? "New schedule").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement:.confirmationAction) { Button("Save") { Task { await save() } }.disabled(busy || tasks.isEmpty || tasks.contains { $0.title.trimmed.isEmpty } || (schedule == nil && (title.trimmed.isEmpty || (recurring && (Int(days) ?? 0) < 1)))) }; ToolbarItem(placement:.bottomBar) { EditButton() } }
        }
    }
    private func save() async {
        busy = true; defer { busy = false }
        do {
            if let schedule { try await session.api.change("api/maintenance/\(schedule.id)/template","PATCH",["cycle":schedule.cycle,"version":schedule.updatedAt,"tasks":tasks.map(\.fields)]) }
            else { try await session.api.change("api/assets/\(asset.id)/maintenance","POST",["title":title,"type":recurring ? "RECURRING" : "ONE_TIME","intervalDays":Int(days) ?? 0,"nextDueDate":fleetDay(due),"tasks":tasks.map(\.fields)]) }
            saved(); dismiss()
        } catch { self.error = error.localizedDescription }
    }
}
