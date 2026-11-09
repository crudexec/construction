import SwiftUI

struct AssetIssuesView: View {
    let asset: Asset
    @EnvironmentObject private var session: SessionStore
    @State private var issues: [Issue] = []
    @State private var error: String?
    @State private var loaded = false
    @State private var create = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if !loaded { ProgressView("Loading issues…") }
            if loaded && issues.isEmpty && error == nil { ContentUnavailableView("No issues reported", systemImage: "checkmark.shield", description: Text("Report a problem to keep this asset's history up to date.")) }
            ForEach(issues) { issue in NavigationLink { IssueDetailView(issueId: issue.id) } label: { VStack(alignment: .leading, spacing: 6) { Text(issue.title).font(.headline); HStack { StatusLabel(status: issue.status); Text(displayName(issue.urgency)).font(.caption).foregroundStyle(.secondary) }; Text(dateLabel(issue.createdAt)).font(.caption).foregroundStyle(.secondary) } } }
        }.navigationTitle("Issues").navigationBarTitleDisplayMode(.inline).task { await load() }.refreshable { await load() }
            .toolbar { Button { create = true } label: { Label("Add issue", systemImage: "plus") }.accessibilityIdentifier("issues.add") }
            .sheet(isPresented: $create) { AssetActionForm(asset: asset, kind: .issue) { Task { await load() }; session.revision += 1 } }
    }
    private func load() async { do { issues = try await session.api.request("api/assets/\(asset.id)/issues"); error = nil } catch { self.error = error.localizedDescription }; loaded = true }
}
struct IssueDetailView: View {
    let issueId: String
    @EnvironmentObject private var session: SessionStore
    @State private var issue: Issue?
    @State private var error: String?
    @State private var comment = ""
    @State private var busy = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if let issue {
                Section { Text(issue.title).font(.title2.bold()); StatusLabel(status: issue.status); DetailLine(title: "Urgency", value: displayName(issue.urgency)); DetailLine(title: "Reported", value: dateLabel(issue.createdAt)); if let text = issue.description { Text(text) } }
                if let reading = issue.meterReading { Section("Reading at report") { Text("\(reading.value.formatted()) \(reading.readingType.lowercased())") } }
                Section("Status") {
                    Menu("Update status") { ForEach(["OPEN", "IN_PROGRESS", "RESOLVED", "CLOSED"], id: \.self) { status in Button(displayName(status)) { Task { busy = true; do { let _: Issue = try await session.api.request("api/assets/issues/\(issueId)", method: "PATCH", body: ["status": status]); await load(); session.revision += 1 } catch { self.error = error.localizedDescription }; busy = false } } } }.disabled(busy)
                }
                Section("Comments") {
                    ForEach(issue.comments ?? []) { item in VStack(alignment: .leading, spacing: 6) { Text(item.content); Text("\(item.author?.fullName ?? "Team member") · \(dateLabel(item.createdAt))").font(.caption).foregroundStyle(.secondary) } }
                    if issue.comments?.isEmpty != false { Text("No comments yet").foregroundStyle(.secondary) }
                    TextField("Add context…", text: $comment, axis: .vertical).lineLimit(2...5).disabled(busy)
                    Button(busy ? "Saving…" : "Post comment") { Task { busy = true; do { let _: CreatedRecord = try await session.api.request("api/assets/issues/\(issueId)/comments", method: "POST", body: ["content": comment.trimmed]); comment = ""; await load() } catch { self.error = error.localizedDescription }; busy = false } }.disabled(busy || comment.trimmed.isEmpty)
                }
            } else if error == nil { ProgressView("Loading issue…") }
        }.navigationTitle("Issue").navigationBarTitleDisplayMode(.inline).task { await load() }.refreshable { await load() }
    }
    private func load() async { do { issue = try await session.api.request("api/assets/issues/\(issueId)"); error = nil } catch { self.error = error.localizedDescription } }
}
struct AssetRequestsView: View {
    let asset: Asset
    @EnvironmentObject private var session: SessionStore
    @State private var requests: [AssetRequest] = []
    @State private var error: String?
    @State private var page = 0
    @State private var pages = 1
    @State private var total = 0
    @State private var create = false
    @State private var busy = false
    @State private var loaded = false
    var body: some View {
        List {
            if asset.status != "AVAILABLE" { Text("Requests can be submitted when this asset is available.").font(.subheadline).foregroundStyle(.secondary) }
            if let error { ErrorNotice(message: error) { Task { await load(reset: page == 0) } } }
            if busy { ProgressView("Loading requests…") }
            if loaded && requests.isEmpty && error == nil { ContentUnavailableView("No requests yet", systemImage: "clock", description: Text("Request this asset for an upcoming job.")) }
            ForEach(requests) { request in Section { Text(request.purpose).font(.headline); StatusLabel(status: request.status); DetailLine(title: "Requested by", value: request.requester?.fullName); DetailLine(title: "Start", value: dateLabel(request.startDate)); DetailLine(title: "End", value: dateLabel(request.endDate)); if let notes = request.notes { Text(notes).font(.subheadline) } } }
            if page < pages { Button("Load more requests") { Task { await load(reset: false) } }.disabled(busy) }
            if loaded && total > 0 { Text("Showing \(requests.count) of \(total) requests").font(.caption).foregroundStyle(.secondary) }
        }.navigationTitle("Requests").navigationBarTitleDisplayMode(.inline).task { await load(reset: true) }.refreshable { await load(reset: true) }
            .toolbar { Button { create = true } label: { Label("New request", systemImage: "plus") }.disabled(asset.status != "AVAILABLE").accessibilityIdentifier("requests.add") }
            .sheet(isPresented: $create) { AssetActionForm(asset: asset, kind: .request) { Task { await load(reset: true) }; session.revision += 1 } }
    }
    private func load(reset: Bool) async {
        guard !busy else { return }; busy = true
        do { let result: RequestPage = try await session.api.request("api/asset-requests", query: [.init(name: "assetId", value: asset.id), .init(name: "page", value: String(reset ? 1 : page + 1)), .init(name: "pageSize", value: "25")]); requests = reset ? result.items : requests + result.items; page = result.page; pages = result.totalPages; total = result.total; error = nil } catch { self.error = error.localizedDescription }; busy = false; loaded = true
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
