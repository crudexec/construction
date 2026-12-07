import SwiftUI

struct AssetRequestsView: View {
    private let scopedAsset: Binding<Asset>?
    private let refreshAsset: () async -> Void
    private var asset: Asset? { scopedAsset?.wrappedValue }
    init(asset: Binding<Asset>? = nil, refreshAsset: @escaping () async -> Void = {}) {
        scopedAsset = asset; self.refreshAsset = refreshAsset
    }
    @EnvironmentObject private var session: SessionStore
    @State private var requests: [AssetRequest] = []
    @State private var search = ""
    @State private var status = ""
    @State private var sort = "Date"
    @State private var ascending = false
    @State private var error: String?
    @State private var confirming: AssetRequest?
    @State private var action = "Approve"
    @State private var busy = false
    @State private var loaded = false
    @State private var create = false
    private let columns = ["Date","Asset","Requester","Purpose","Project","Status"]
    private func value(_ row: AssetRequest, _ column: String) -> String {
        switch column {
        case "Asset": return row.asset?.label ?? asset?.name ?? ""
        case "Requester": return row.requester?.fullName ?? ""
        case "Purpose": return row.purpose
        case "Project": return row.project?.title ?? ""
        case "Status": return displayName(row.status)
        default: return row.createdAt ?? ""
        }
    }
    private var visible: [AssetRequest] {
        requests.filter { row in
            (status.isEmpty || row.status == status) && (search.isEmpty || columns.contains { value(row, $0).localizedCaseInsensitiveContains(search) })
        }.sorted { a, b in
            let comparison = value(a, sort).localizedStandardCompare(value(b, sort))
            return comparison == .orderedSame ? a.id < b.id : comparison == (ascending ? .orderedAscending : .orderedDescending)
        }
    }
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if !loaded { ProgressView("Loading requests…") }
            FleetChoices(label: "Status", choices: ["PENDING","APPROVED","REJECTED","RETURNED"], value: $status, all: true)
            FleetSortMenu(fields: columns, field: $sort, ascending: $ascending)
            if loaded && visible.isEmpty { Text(requests.isEmpty ? "No requests yet" : "No matching requests") }
            ForEach(visible) { request in
                Section {
                    Text(request.purpose).font(.headline)
                    if asset == nil, let item = request.asset { NavigationLink(item.label) { AssetDetailView(assetId: item.id) } }
                    StatusLabel(status: request.status)
                    DetailLine(title: "Requested by", value: request.requester?.fullName)
                    DetailLine(title: "Requested on", value: dateLabel(request.createdAt))
                    DetailLine(title: "Project", value: request.project?.title)
                    DetailLine(title: "Start", value: dateLabel(request.startDate))
                    DetailLine(title: "End", value: dateLabel(request.endDate))
                    if let notes = request.notes { Text(notes).font(.subheadline) }
                    if session.user?.role == "ADMIN" {
                        if request.status == "PENDING" {
                            if asset == nil || asset?.status == "AVAILABLE" {
                                Button("Approve request") { action = "Approve"; confirming = request }
                                    .accessibilityIdentifier("requests.approve.\(request.id)")
                            }
                            Button("Reject request") { action = "Reject"; confirming = request }
                        } else if request.status == "APPROVED" {
                            Button("Mark returned") { action = "Return"; confirming = request }
                        }
                    }
                }
            }
        }.disabled(busy).navigationTitle("Requests").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Asset, purpose, requester or project")
            .task { await load() }.refreshable { await refreshAsset(); await load() }
            .toolbar { if let asset { Button { create = true } label: { Label("New request", systemImage: "plus") }
                .disabled(busy || asset.status != "AVAILABLE").accessibilityIdentifier("requests.add") } }
            .sheet(isPresented: $create) { if let asset { AssetActionForm(asset: asset, kind: .request) { Task { await load() }; session.revision += 1 } } }
            .alert(action + " this request?", isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }), presenting: confirming) { row in
                Button("Cancel", role: .cancel) {}
                if action == "Return" {
                    Button("Returned in good condition") { Task { await update(row, condition: "GOOD") } }
                    Button("Returned damaged") { Task { await update(row, condition: "DAMAGED") } }
                } else { Button(action) { Task { await update(row) } } }
            } message: { row in Text(row.purpose) }
    }
    private func update(_ row: AssetRequest, condition: String? = nil) async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        do {
            try await session.api.change("api/asset-requests/\(row.id)/" + action.lowercased(), "POST", condition.map { ["condition": $0] } ?? [:])
            session.revision += 1; await refreshAsset(); await load()
        } catch { let message = error.localizedDescription; await load(); self.error = message }
    }
    private func load() async {
        do {
            if let asset { requests = try await session.api.request("api/assets/\(asset.id)/requests") }
            else { requests = try await session.api.fleetRequests() }
            error = nil
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loaded = true
    }
}

struct FleetSortMenu: View {
    let fields: [String]
    @Binding var field: String
    @Binding var ascending: Bool
    var body: some View {
        Menu {
            Picker("Sort by", selection: $field) { ForEach(fields, id: \.self) { Text($0).tag($0) } }
            Toggle("Ascending", isOn: $ascending)
        } label: { Label("Sort by " + field, systemImage: ascending ? "arrow.up" : "arrow.down") }
    }
}

struct MeterReadingsView: View {
    let asset: Asset
    @EnvironmentObject private var session: SessionStore
    @State private var readings: [MeterReading] = []
    @State private var error: String?
    @State private var loaded = false
    @State private var create = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if !loaded { ProgressView("Loading readings…") }
            if loaded && readings.isEmpty && error == nil { ContentUnavailableView("No meter readings", systemImage: "gauge.with.dots.needle.50percent", description: Text("Record hours or miles to keep a dated usage history.")) }
            ForEach(readings) { reading in VStack(alignment: .leading, spacing: 6) { Text("\(reading.value.formatted()) \(reading.readingType.lowercased())").font(.headline); Text(dateLabel(reading.recordedAt)).font(.caption).foregroundStyle(.secondary); if let notes = reading.notes { Text(notes).font(.subheadline) } } }
        }.navigationTitle("Meter readings").navigationBarTitleDisplayMode(.inline).task { await load() }.refreshable { await load() }
            .toolbar { Button { create = true } label: { Label("Add reading", systemImage: "plus") } }
            .sheet(isPresented: $create) { AssetActionForm(asset: asset, kind: .reading) { Task { await load() } } }
    }
    private func load() async { do { readings = try await session.api.request("api/assets/\(asset.id)/meter-readings"); error = nil } catch { self.error = error.localizedDescription }; loaded = true }
}
enum AssetActionKind { case issue, request, reading
    var title: String { switch self { case .issue: return "Report an issue"; case .request: return "Request asset"; case .reading: return "Add meter reading" } }
    var route: String { switch self { case .issue: return "issues"; case .request: return "requests"; case .reading: return "meter-readings" } }
}
struct CreatedRecord: Decodable { let id: String }
struct AssetActionForm: View {
    let asset: Asset
    let kind: AssetActionKind
    var saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var urgency = "MEDIUM"
    @State private var readingType = "HOURS"
    @State private var value = ""
    @State private var start = Date()
    @State private var end = Date()
    @State private var hasEnd = false
    @State private var error: String?
    @State private var busy = false
    private var meter: Double? { Double(value.replacingOccurrences(of: ",", with: ".")) }
    private var valid: Bool {
        if kind == .request { return !title.trimmed.isEmpty && (!hasEnd || end >= start) }
        return (kind == .reading || !title.trimmed.isEmpty) && meter != nil && meter!.isFinite && meter! >= 0
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Asset") { Text(asset.name).font(.headline); Text(asset.identifier).font(.caption).foregroundStyle(.secondary) }
                if kind != .reading { Section(kind == .issue ? "Issue" : "Request") { TextField(kind == .issue ? "Issue title (required)" : "Purpose (required)", text: $title, axis: .vertical).lineLimit(2...4).accessibilityIdentifier("action.title"); if kind == .issue { Picker("Urgency", selection: $urgency) { ForEach(["LOW", "MEDIUM", "HIGH", "URGENT"], id: \.self) { Text(displayName($0)).tag($0) } } } } }
                if kind != .request {
                    Section { Picker("Meter", selection: $readingType) { Text("Hours").tag("HOURS"); Text("Miles").tag("MILES") }; TextField("Current reading (required)", text: $value).keyboardType(.decimalPad).accessibilityIdentifier("action.reading") } header: { Text("Meter reading") } footer: { Text("This reading is saved to the asset's dated meter history.") }
                } else {
                    Section("Dates") { DatePicker("Start", selection: $start, displayedComponents: .date); Toggle("Add end date", isOn: $hasEnd); if hasEnd { DatePicker("End", selection: $end, in: start..., displayedComponents: .date) } }
                }
                Section(kind == .issue ? "Description" : "Notes") { TextField("Additional context", text: $notes, axis: .vertical).lineLimit(3...8) }
                if kind == .request { Text("Your request will be submitted for approval.").font(.footnote).foregroundStyle(.secondary) }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }; ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Submit") { Task { await save() } }.disabled(busy || !valid).fontWeight(.semibold).accessibilityIdentifier("action.submit") } }
                .interactiveDismissDisabled(busy)
        }
    }
    private func save() async {
        guard valid, !busy else { return }; busy = true; error = nil
        var body: [String: Any] = [:]
        switch kind {
        case .issue: body = ["title": title.trimmed, "description": notes.trimmed, "urgency": urgency, "status": "OPEN", "meterReadingType": readingType, "meterReadingValue": meter!]
        case .reading: body = ["readingType": readingType, "value": meter!, "notes": notes.trimmed, "recordedAt": ISO8601DateFormatter().string(from: Date())]
        case .request:
            let formatter = DateFormatter(); formatter.calendar = Calendar(identifier: .gregorian); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.dateFormat = "yyyy-MM-dd"
            body = ["purpose": title.trimmed, "notes": notes.trimmed, "startDate": formatter.string(from: start)]
            if hasEnd { body["endDate"] = formatter.string(from: end) }
        }
        do { let _: CreatedRecord = try await session.api.request("api/assets/\(asset.id)/\(kind.route)", method: "POST", body: body); saved(); dismiss() } catch { self.error = error.localizedDescription }; busy = false
    }
}
