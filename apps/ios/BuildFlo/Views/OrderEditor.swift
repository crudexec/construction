import SwiftUI

struct OrderEditor: View {
    let order: RepairOrder?, reviewed: [Repair], saved: () -> Void
    var closeTab: (() -> Void)?
    var transfer: ((RepairOrder) -> Void)?
    @EnvironmentObject private var workspace: OrderWorkspace
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var asset: FleetAsset?
    @State private var choosing = false
    @State private var candidates: [Repair] = []
    @State private var selected: Set<String>
    @State private var title: String
    @State private var nodes: [RepairNode]
    @State private var status: String
    @State private var scheduled: Bool
    @State private var hasEnd: Bool
    @State private var start: Date
    @State private var end: Date
    @State private var assignee: String
    @State private var users: [Person] = []
    @State private var estimates: [String: String]
    @State private var busy = false
    @State private var loading = false
    @State private var confirm = false
    @State private var error: String?
    @State private var reviewedLinks = Set<String>()
    @State private var initialVersion: String?
    @State private var draftVersion: String?
    @State private var checkedDraft = false
    @State private var editorID = UUID()
    private var linksToRemove: [OrderLink] {
        guard let order, let asset, asset.id != order.asset?.id else { return [] }
        let issues = (order.issues ?? []).compactMap { link -> OrderLink? in
            (link.issue.asset?.id ?? link.issue.assetId) == asset.id ? nil : OrderLink(id: link.issue.id, title: link.issue.title)
        }
        return issues + (order.importedServiceEntries ?? []).filter { $0.assetId != asset.id }.map { OrderLink(id: $0.id, title: $0.title) }
    }
    private let fields = ["estimatedDuration","actualDuration","estimatedCost","actualCost"]
    private let labels = ["Estimated hours","Actual hours","Estimated cost","Actual cost"]
    init(asset: FleetAsset? = nil, order: RepairOrder? = nil, reviewed: [Repair] = [], closeTab: (() -> Void)? = nil, transfer: ((RepairOrder) -> Void)? = nil, saved: @escaping () -> Void) {
        _initialVersion = State(initialValue: order?.updatedAt)
        self.closeTab = closeTab; self.transfer = transfer
        self.order = order; self.reviewed = reviewed; self.saved = saved
        _asset = State(initialValue: order?.asset ?? asset); _selected = State(initialValue: Set(reviewed.map(\.id)))
        _title = State(initialValue: order?.title ?? ""); _status = State(initialValue: order?.status ?? "SCHEDULED")
        _nodes = State(initialValue: order?.descriptionFormat ?? [.text(order?.description ?? "")])
        _scheduled = State(initialValue: order?.scheduledDate != nil); _hasEnd = State(initialValue: order?.scheduledEndDate != nil)
        _start = State(initialValue: fleetDate(order?.scheduledDate) ?? Date()); _end = State(initialValue: fleetDate(order?.scheduledEndDate ?? order?.scheduledDate) ?? Date())
        _assignee = State(initialValue: order?.assignedToId ?? "")
        _estimates = State(initialValue: ["estimatedDuration":order?.estimatedDuration,"actualDuration":order?.actualDuration,"estimatedCost":order?.estimatedCost,"actualCost":order?.actualCost].compactMapValues { $0.map { String($0) } })
    }
    var body: some View {
        NavigationStack { Form {
            Section("Asset") {
                if reviewed.isEmpty && (order == nil || order?.importedServiceEntries != nil) { Button(asset?.label ?? "Choose an asset") { choosing = true } }
                else { Text(asset?.label ?? "Unassigned asset") }
                if !linksToRemove.isEmpty {
                    ForEach(linksToRemove) { link in Label(link.title, systemImage: "link") }
                    Toggle("Unlink these items and keep their history on the original asset", isOn: Binding(
                        get: { Set(linksToRemove.map(\.id)) == reviewedLinks },
                        set: { reviewedLinks = $0 ? Set(linksToRemove.map(\.id)) : [] }
                    ))
                }
            }
            if order == nil && asset != nil {
                Section("Issues for this asset") {
                    if loading { ProgressView() }
                    else if candidates.isEmpty { Text("No open issues").foregroundStyle(.secondary) }
                    else { Button(selected.count == candidates.count ? "Deselect all" : "Select all") { selected = selected.count == candidates.count ? [] : Set(candidates.map(\.id)) }
                        ForEach(candidates) { row in Toggle(row.title, isOn: Binding(get: { selected.contains(row.id) }, set: { if $0 { selected.insert(row.id) } else { selected.remove(row.id) } })) }
                    }
                }
            }
            Section("Details") {
                TextField("Title (optional)", text: $title, axis: .vertical)
                if order != nil { FleetChoices(label: "Status", choices: orderStates, value: $status) }
                Toggle("Schedule work", isOn: $scheduled)
                if scheduled {
                    DatePicker("Start", selection: $start, displayedComponents: .date)
                    Toggle("Add end date", isOn: $hasEnd)
                    if hasEnd { DatePicker("End", selection: $end, in: start..., displayedComponents: .date) }
                }
            }
            Section("Description") { RepairDescription(initial: nodes) { nodes = $0 }.frame(minHeight: 260).id(editorID) }
            Section("Assignment and estimates") {
                Picker("Assigned to", selection: $assignee) { Text("Unassigned").tag(""); if !assignee.isEmpty && !users.contains(where: { $0.id == assignee }) { Text("Current assignee").tag(assignee) }; ForEach(users, id: \.id) { if let id = $0.id { Text($0.fullName).tag(id) } } }
                ForEach(fields.indices, id: \.self) { i in LabeledContent(labels[i]) { TextField("Optional", text: Binding(get: { estimates[fields[i]] ?? "" }, set: { estimates[fields[i]] = $0 })).keyboardType(.decimalPad).multilineTextAlignment(.trailing) } }
            }
            if let order {
                Section("Draft on this device") {
                    Button("Save draft and close") {
                        do { try storeDraft(order); closeEditor() } catch { self.error = error.localizedDescription }
                    }
                    if draftVersion != nil {
                        Button("Discard saved draft", role: .destructive) {
                            do { try removeDraft(); closeEditor() } catch { self.error = error.localizedDescription }
                        }
                    }
                    if let draftVersion, draftVersion != order.updatedAt {
                        Text("The order changed after this draft was started. Copy any notes you need, then discard this draft to edit the latest version.")
                    }
                }
            }
            if let error { ErrorNotice(message: error) }
        }.disabled(busy).navigationTitle(order == nil ? "New work order" : "Edit work order").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if closeTab == nil {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
            }
            if let transfer, let order, workspace.order == nil {
                ToolbarItem(placement: .bottomBar) {
                    Button { do { try storeDraft(order); transfer(order); dismiss() } catch { self.error = error.localizedDescription } }
                        label: { Label("Open in editor tab", systemImage: "rectangle.on.rectangle") }
                        .disabled(busy)
                }
            }
            ToolbarItem(placement: .confirmationAction) { Button("Save") {
                if order != nil && order?.status != status && status == "COMPLETED" { confirm = true } else { Task { await save() } }
            }.disabled(busy || loading || (order == nil && asset == nil) || !linksToRemove.allSatisfy { reviewedLinks.contains($0.id) } || (draftVersion != nil && draftVersion != order?.updatedAt)) }
        }
        .sheet(isPresented: $choosing) { FleetAssetPicker { asset = $0; reviewedLinks = []; selected = []; candidates = [] } }
        .onDisappear { keepTabDraft() }
        .onChange(of: scenePhase) { _, phase in if phase == .inactive { keepTabDraft() } }
        .onChange(of: start) { _, value in if end < value { end = value } }
        .confirmationDialog("Complete this order and resolve open linked issues?", isPresented: $confirm) { Button("Complete work order") { Task { await save() } } }
        .onAppear {
            guard !checkedDraft, order != nil else { return }
            checkedDraft = true
            do { try restoreDraft() } catch { self.error = error.localizedDescription }
        }
        .task { do { users = try await session.api.request("api/users") } catch { self.error = error.localizedDescription } }
        .task(id: asset?.id) { guard order == nil, let asset else { return }
            loading = true
            do { let issues: [Repair] = try await session.api.request("api/assets/issues", query: [.init(name: "assetId", value: asset.id)])
                try Task.checkCancellation(); candidates = issues.filter { $0.status == "OPEN" || selected.contains($0.id) }
                // Preserve the reviewed versions so a concurrent status change is detected by the server.
                if reviewed.contains(where: { row in !issues.contains { $0.id == row.id } }) { error = "A selected issue is no longer available. Review the issue list." }
            } catch { if Task.isCancelled { return }; self.error = error.localizedDescription }
            loading = false
        } }.interactiveDismissDisabled(busy)
    }
    private func closeEditor() {
        if let closeTab { closeTab() } else { dismiss() }
    }
    private func keepTabDraft() {
        guard checkedDraft, closeTab != nil, let order, workspace.order?.id == order.id else { return }
        do { try storeDraft(order) } catch { self.error = error.localizedDescription }
    }
    private struct OrderLink: Identifiable { let id: String, title: String }
    private func draftFile() throws -> URL {
        guard let order, let user = session.user else { throw APIError(message: "Sign in to access this draft.") }
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return SavedOrderDraft.file(in: folder, server: session.api.baseURL, user: user, orderID: order.id)
    }
    private func storeDraft(_ order: RepairOrder) throws {
        let draft = SavedOrderDraft(version: draftVersion ?? initialVersion ?? order.updatedAt, asset: asset, title: title, nodes: nodes, status: status,
                          scheduled: scheduled, hasEnd: hasEnd, start: start, end: end, assignee: assignee,
                          estimates: estimates, links: reviewedLinks)
        try draft.write(to: draftFile())
    }
    private func restoreDraft() throws {
        let file = try draftFile()
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let draft = try SavedOrderDraft.read(from: file)
        asset = draft.asset; title = draft.title; nodes = draft.nodes; status = draft.status
        scheduled = draft.scheduled; hasEnd = draft.hasEnd; start = draft.start; end = draft.end
        assignee = draft.assignee; estimates = draft.estimates; reviewedLinks = draft.links
        draftVersion = draft.version; editorID = UUID()
    }
    private func removeDraft() throws {
        let file = try draftFile()
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }
    private func save() async {
        guard !busy else { return }
        var body: [String: Any] = ["title":title, "assignedToId":assignee.isEmpty ? NSNull() as Any : assignee,
          "scheduledDate":scheduled ? fleetDay(start) as Any : NSNull(), "scheduledEndDate":scheduled && hasEnd ? fleetDay(end) as Any : NSNull()]
        for key in fields {
            let value = (estimates[key] ?? "").trimmed
            if value.isEmpty { body[key] = NSNull() }
            else if let number = Double(value), number.isFinite, number >= 0 { body[key] = number }
            else { error = "Enter a positive amount or zero for each cost and duration."; return }
        }
        busy = true; defer { busy = false }
        do {
            body["descriptionFormat"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(nodes))
            if let order {
                if let asset, asset.id != order.asset?.id {
                    guard order.importedServiceEntries != nil, linksToRemove.allSatisfy({ reviewedLinks.contains($0.id) }) else {
                        throw APIError(message: "Review the linked items before changing the asset.")
                    }
                    body["assetId"] = asset.id
                    body["unlinkIds"] = linksToRemove.map(\.id)
                }
                if scheduled == (order.scheduledDate != nil), !scheduled || fleetDay(start) == order.scheduledDate.map({ String($0.prefix(10)) }) {
                    body.removeValue(forKey: "scheduledDate")
                }
                if (scheduled && hasEnd) == (order.scheduledEndDate != nil), !(scheduled && hasEnd) || fleetDay(end) == order.scheduledEndDate.map({ String($0.prefix(10)) }) {
                    body.removeValue(forKey: "scheduledEndDate")
                }
                body["status"] = status; body["expectedUpdatedAt"] = draftVersion ?? initialVersion ?? order.updatedAt
                try await session.api.change("api/work-orders/\(order.id)", "PATCH", body)
                try? removeDraft()
            } else if let asset {
                body["assetId"] = asset.id; body["issueIds"] = candidates.map(\.id).filter(selected.contains)
                body["reviewedStatuses"] = Dictionary(uniqueKeysWithValues: reviewed.filter { selected.contains($0.id) }.map { ($0.id,$0.status) })
                try await session.api.change("api/work-orders","POST",body)
            }
            closeEditor(); saved()
        } catch { self.error = error.localizedDescription }
    }
}
