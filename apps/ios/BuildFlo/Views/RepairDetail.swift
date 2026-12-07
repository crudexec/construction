import SwiftUI

struct RepairDetail: View {
    let id: String
    @EnvironmentObject private var session: SessionStore
    @State private var row: Repair?
    @State private var selectedIssue: Repair?
    @State private var error: String?
    var body: some View {
        Form {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if let row {
                Section { if let asset = row.asset { Text(asset.label).font(.headline) }; DetailLine(title: "Reported by", value: row.reporter); DetailLine(title: "Reported", value: dateLabel(row.createdAt))
                    if let reading = row.meterReading { DetailLine(title: "Meter at report", value: "\(reading.value.formatted()) \(reading.readingType.lowercased())") } }
                if row.asset != nil {
                    Button { selectedIssue = row } label: {
                        Label("Add to work order", systemImage: "list.clipboard")
                    }
                }
                RepairFields(row: row) { await load() }
                NavigationLink("Photos & documents") { AssetAttachmentsView(owner: .issue(id)) }
            } else if error == nil { ProgressView() }
        }.navigationTitle("Issue").navigationBarTitleDisplayMode(.inline).task { await load() }.refreshable { await load() }
        .sheet(item: $selectedIssue) { issue in
            if let asset = issue.asset {
                IssueBundle(asset: asset, issues: [issue]) {
                    session.revision += 1
                    Task { await load() }
                }
            }
        }
    }
    private func load() async { do { row = try await session.api.request("api/assets/issues/\(id)"); error = nil } catch { self.error = error.localizedDescription } }
}
struct RepairFields: View {
    let row: Repair
    var reload: () async -> Void
    @EnvironmentObject private var session: SessionStore
    @State private var title: String
    @State private var notes: String
    @State private var status: String
    @State private var urgency: String
    @State private var part = ""
    @State private var comment = ""
    @State private var partKey = UUID()
    @State private var busy = false
    @State private var error: String?
    @State private var baseVersion: String?
    init(row: Repair, reload: @escaping () async -> Void) {
        self.row = row; self.reload = reload
        _report = State(initialValue: ReportCorrection(row))
        _title = State(initialValue: row.title); _notes = State(initialValue: row.description ?? "")
        _status = State(initialValue: row.status); _urgency = State(initialValue: row.urgency); _baseVersion = State(initialValue: row.updatedAt)
    }
    @State private var report: ReportCorrection
    @State private var users: [Person] = []
    private var path: String { "api/assets/issues/\(row.id)" }
    var body: some View {
        Group {
            TextField("Issue title", text: $title, axis: .vertical)
            TextField("Repair notes", text: $notes, axis: .vertical).lineLimit(3...10)
            FleetChoices(label: "Status", choices: repairStates, value: $status)
            FleetChoices(label: "Urgency", choices: repairPriorities, value: $urgency)
            DisclosureGroup("Report details") {
                Picker("Reported by", selection: $report.person) {
                    Text("Guest or unknown").tag("")
                    if let person = row.reportedBy, !users.contains(where: { $0.id == person.id }), let id = person.id {
                        Text(person.fullName).tag(id)
                    }
                    ForEach(users, id: \.id) { person in if let id = person.id { Text(person.fullName).tag(id) } }
                }
                if report.person.isEmpty { TextField("Guest reporter name", text: $report.guest) }
                DatePicker("Reported at", selection: $report.date)
                TextField("Meter at report", text: $report.reading).keyboardType(.decimalPad)
                FleetChoices(label: "Meter unit", choices: ["HOURS","MILES"], value: $report.unit)
            }
            Button("Save issue details") { change {
                var body = try report.changes(from: row)
                body.merge(["title":title,"description":notes,"status":status,"urgency":urgency]) { _, new in new }; body["expectedUpdatedAt"] = baseVersion
                try await session.api.change(path,"PATCH",body)
            } }.disabled(title.trimmed.isEmpty)
            DisclosureGroup("Parts needed (\(row.parts?.filter(\.checked).count ?? 0)/\(row.parts?.count ?? 0))") {
                ForEach(row.parts ?? []) { item in
                    HStack {
                        Button { change { try await session.api.change(path + "/parts","PATCH",["checked":!item.checked],query:[.init(name:"partId",value:item.id)]) } } label: { Label(item.name, systemImage: item.checked ? "checkmark.square.fill" : "square") }.buttonStyle(.borderless)
                        Spacer()
                        Button(role: .destructive) { change { try await session.api.change(path + "/parts","DELETE",query:[.init(name:"partId",value:item.id)]) } } label: { Image(systemName:"minus.circle") }.buttonStyle(.borderless).accessibilityLabel("Remove \(item.name)")
                    }
                }
                TextField("Part name", text: $part)
                Button("Add part") { change { try await session.api.change(path + "/parts","POST",["name":part,"clientPartId":partKey.uuidString]); part = ""; partKey = UUID() } }.disabled(part.trimmed.isEmpty)
            }
            DisclosureGroup("Comments (\(row.comments?.count ?? 0))") {
                ForEach(row.comments ?? []) { item in VStack(alignment: .leading) { Text(item.content); Text("\(item.author?.fullName ?? "Team member") · \(dateLabel(item.createdAt))").font(.caption).foregroundStyle(.secondary) } }
                TextField("Add context", text: $comment, axis: .vertical)
                Button("Post comment") { change { try await session.api.change(path + "/comments","POST",["content":comment]); comment = "" } }.disabled(comment.trimmed.isEmpty)
            }
            if let error { ErrorNotice(message: error) }
        }.disabled(busy)
        .task { do { users = try await session.api.request("api/users") } catch { self.error = error.localizedDescription } }
        .onChange(of: row.updatedAt) { _, version in title = row.title; notes = row.description ?? ""; status = row.status; urgency = row.urgency; baseVersion = version; report = ReportCorrection(row) }
    }
    private func change(_ action: @escaping () async throws -> Void) {
        guard !busy else { return }; busy = true
        Task { defer { busy = false }
            do { try await action(); error = nil; await reload(); session.revision += 1 }
            catch { self.error = error.localizedDescription; if (error as? APIError)?.status == 409 { await reload() } }
        }
    }
}
struct OrderDetail: View {
    let id: String
    @EnvironmentObject private var workspace: OrderWorkspace
    @State private var transfer: RepairOrder?
    @EnvironmentObject private var session: SessionStore
    @State private var order: RepairOrder?
    @State private var expanded = Set<String>()
    @State private var edit = false
    @State private var link = false
    @State private var create = false
    @State private var busy = false
    @State private var removing: Repair?
    @State private var error: String?
    private var path: String { "api/work-orders/\(id)" }
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if let order {
                Section {
                    Text(order.title).font(.title2.bold()); Text(order.asset?.label ?? "Unassigned asset")
                    DetailLine(title: "Status", value: displayName(order.status))
                    DetailLine(title: "Start", value: order.scheduledDate.map { String($0.prefix(10)) })
                    DetailLine(title: "End", value: order.scheduledEndDate.map { String($0.prefix(10)) })
                    DetailLine(title: "Created", value: dateLabel(order.createdAt)); DetailLine(title: "Last updated", value: dateLabel(order.updatedAt))
                }
                Section("Description") {
                    if let nodes = order.descriptionFormat { RepairDescription(initial: nodes, editable: false).frame(minHeight: 180).id(order.updatedAt) }
                    else { Text(order.description ?? "No description").textSelection(.enabled) }
                }
                Section("Issues") {
                    let rows = (order.issues ?? []).map(\.issue)
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        DisclosureGroup(isExpanded: Binding(get: { expanded.contains(row.id) }, set: { if $0 { expanded.insert(row.id) } else { expanded.remove(row.id) } })) {
                            RepairFields(row: row) { await load() }
                            NavigationLink("Issue photos & documents") { AssetAttachmentsView(owner: .issue(row.id)) }
                            if index > 0 && rows[index-1].closed == row.closed { Button("Move up") { move(row,rows[index-1],"up") } }
                            if index+1 < rows.count && rows[index+1].closed == row.closed { Button("Move down") { move(row,rows[index+1],"down") } }
                            Button("Remove from order", role: .destructive) { removing = row }
                        } label: { VStack(alignment: .leading) { Text(row.title).strikethrough(row.closed); Text(displayName(row.status)).font(.caption).foregroundStyle(.secondary) } }
                    }
                    if order.asset != nil { Button("Add existing issues") { link = true }; Button("Create issue on order") { create = true } }
                }
                Section { NavigationLink("Work order photos & documents") { AssetAttachmentsView(owner: .order(id)) } }
            } else if error == nil { ProgressView() }
        }.disabled(busy).navigationTitle("Work order").navigationBarTitleDisplayMode(.inline)
        .toolbar { if order != nil {
            Button(workspace.order?.id == id ? "Resume edit" : "Edit") {
                if workspace.order?.id == id { workspace.tab = "order-editor" } else { edit = true }
            }
        } }
        .task(id: session.revision) { await load() }.refreshable { await load() }
        .fullScreenCover(isPresented: $edit, onDismiss: {
            if let transfer { workspace.open(transfer); self.transfer = nil }
            Task { await load() }
        }) { if let order { OrderEditor(order: order, transfer: { transfer = $0 }) { session.revision += 1 } } }
        .sheet(isPresented: $link) { if let order, let asset = order.asset { OrderIssuePicker(orderId: id, asset: asset, linked: Set((order.issues ?? []).map(\.issue.id))) { Task { await load() }; session.revision += 1 } } }
        .sheet(isPresented: $create) { if let asset = order?.asset { NewOrderIssue(asset: asset, orderId: id) { Task { await load() }; session.revision += 1 } } }
        .confirmationDialog("Remove this issue from the work order?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { row in Button("Remove from order", role: .destructive) { change { try await session.api.change(path + "/issues","DELETE",query:[.init(name:"issueId",value:row.id)]) } } }
    }
    private func move(_ row: Repair, _ other: Repair, _ direction: String) { change { try await session.api.change(path + "/issues","PATCH",["issueId":row.id,"neighborId":other.id,"direction":direction]) } }
    private func change(_ action: @escaping () async throws -> Void) { busy = true; Task { defer { busy = false }; do { try await action(); await load(); session.revision += 1 } catch { await load(); self.error = error.localizedDescription } } }
    private func load() async { do { order = try await session.api.request(path); error = nil } catch { self.error = error.localizedDescription } }
}
private struct OrderIssuePicker: View {
    let orderId: String, asset: FleetAsset, linked: Set<String>, saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [Repair] = []
    @State private var selected = Set<String>()
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack { Form {
            ForEach(rows) { row in Toggle(row.title + " · " + displayName(row.status), isOn: Binding(get: { selected.contains(row.id) }, set: { if $0 { selected.insert(row.id) } else { selected.remove(row.id) } })) }
            if rows.isEmpty && error == nil { Text("No available issues") }
            if let error { ErrorNotice(message: error) }
        }.navigationTitle("Add existing issues").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Add") { Task {
            busy = true; defer { busy = false }; do { try await session.api.change("api/work-orders/\(orderId)/issues","POST",["issueIds":rows.filter { selected.contains($0.id) }.map(\.id)]); saved(); dismiss() } catch { self.error = error.localizedDescription }
        } }.disabled(selected.isEmpty) } }.disabled(busy).task { do {
            let result: [Repair] = try await session.api.request("api/assets/issues", query: [.init(name:"assetId",value:asset.id)]); rows = result.filter { !linked.contains($0.id) }
        } catch { self.error = error.localizedDescription } } }
    }
}
private struct NewOrderIssue: View {
    let asset: FleetAsset, orderId: String, saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var urgency = "MEDIUM"
    @State private var issueId = UUID()
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack { Form {
            Text(asset.label); TextField("Issue title", text: $title); TextField("Repair notes", text: $notes, axis: .vertical)
            FleetChoices(label: "Urgency", choices: repairPriorities, value: $urgency)
            if let error { ErrorNotice(message: error) }
        }.navigationTitle("Create issue").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Create") { Task {
            busy = true; defer { busy = false }; do { try await session.api.change("api/assets/\(asset.id)/issues","POST",["title":title,"description":notes,"urgency":urgency,"workOrderId":orderId,"clientIssueId":issueId.uuidString]); saved(); dismiss() } catch { self.error = error.localizedDescription }
        } }.disabled(title.trimmed.isEmpty) } }.disabled(busy) }
    }
}
