import SwiftUI

enum HistoryKind {
    case service, inspection
    var title: String { self == .service ? "Service history" : "Inspections" }
    var fields: [String] {
        self == .service ? ["Date", "Title", "Type", "Cost", "Quantity", "Meter", "Performed by", "Recorded by"]
        : ["Date", "Type", "Result", "Inspector", "Certificate", "Expires"]
    }
}

private enum HistoryRow: Identifiable {
    case service(ServiceRecord, imported: Bool)
    case inspection(FleetInspection)
    var id: String {
        switch self {
        case .service(let row, let imported): return (imported ? "import-" : "service-") + row.id
        case .inspection(let row): return row.id
        }
    }
    func value(_ field: String) -> String {
        switch self {
        case .service(let row, _):
            switch field {
            case "Date": return row.performedDate ?? ""
            case "Title": return row.label
            case "Type": return displayName(row.serviceType ?? row.type ?? "")
            case "Cost": return row.cost.map { String($0) } ?? ""
            case "Quantity": return row.quantity.map { String($0) } ?? ""
            case "Meter": return row.meterReadingAtService.map { String($0) } ?? ""
            case "Performed by": return row.performedBy?.fullName ?? ""
            case "Recorded by": return row.recordedByName ?? ""
            default: return ""
            }
        case .inspection(let row):
            switch field {
            case "Date": return row.inspectionDate
            case "Type": return row.inspectionType
            case "Result": return row.passed ? "Passed" : "Failed"
            case "Inspector": return row.inspectorName ?? ""
            case "Certificate": return row.certificateNumber ?? ""
            case "Expires": return row.expiryDate ?? ""
            default: return ""
            }
        }
    }
}

private struct HistoryFieldEdit: Identifiable {
    let id = UUID()
    let recordID: String, field: String, title: String
    var text: String?, number: Double?
    var numeric: Bool { ["quantity", "cost", "meterReadingAtService"].contains(field) }
    var initial: String { text ?? number.map { String($0) } ?? "" }
    var previous: Any { if let number { return number }; if let text { return text }; return NSNull() }
}

struct FleetHistory: View {
    let asset: Asset, kind: HistoryKind
    @EnvironmentObject private var session: SessionStore
    @State private var rows: [HistoryRow] = []
    @State private var search = ""
    @State private var sort = "Date"
    @State private var ascending = false
    @State private var loaded = false
    @State private var updating = false
    @State private var editing: HistoryFieldEdit?
    @State private var error: String?
    private var base: String { "api/assets/" + asset.id }
    private var visible: [HistoryRow] {
        rows.filter { row in search.isEmpty || kind.fields.contains { row.value($0).localizedCaseInsensitiveContains(search) } }
            .sorted { a, b in
                let left = a.value(sort), right = b.value(sort)
                if left.isEmpty != right.isEmpty { return !left.isEmpty }
                let comparison: ComparisonResult
                if ["Cost", "Quantity", "Meter"].contains(sort), let l = Double(left), let r = Double(right) {
                    comparison = NSNumber(value: l).compare(NSNumber(value: r))
                } else { comparison = left.localizedStandardCompare(right) }
                return comparison == .orderedSame ? a.id < b.id : comparison == (ascending ? .orderedAscending : .orderedDescending)
            }
    }
    var body: some View {
        List {
            FleetSortMenu(fields: kind.fields, field: $sort, ascending: $ascending)
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if !loaded { ProgressView() }
            if loaded && visible.isEmpty && error == nil { Text(search.isEmpty ? "No records yet" : "No matching records") }
            ForEach(visible) { item in
                switch item {
                case .service(let row, let imported): service(row, imported: imported)
                case .inspection(let row): inspection(row)
                }
            }
        }.navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Search " + kind.title.lowercased())
            .task { await load() }.refreshable { await load() }
            .sheet(item: $editing) { edit in
                HistoryValueEditor(edit: edit) { value in
                    try await persist(id: edit.recordID, field: edit.field, value: value, previous: edit.previous)
                }
            }
    }
    private func service(_ row: ServiceRecord, imported: Bool) -> some View {
        Section {
            Text(row.label).font(.headline)
            DetailLine(title: "Performed", value: dateLabel(row.performedDate))
            if let type = row.serviceType { DetailLine(title: "Type", value: displayName(type)) }
            if let cost = row.cost { DetailLine(title: "Cost", value: cost.formatted(.currency(code: session.user?.company.currency ?? "USD"))) }
            if let qty = row.quantity { DetailLine(title: "Quantity", value: [qty.formatted(), row.quantityUnit].compactMap { $0 }.joined(separator: " ")) }
            if let meter = row.meterReadingAtService { DetailLine(title: "Meter", value: meter.formatted()) }
            DetailLine(title: imported ? "Recorded by" : "Performed by", value: imported ? row.recordedByName : row.performedBy?.fullName)
            if let notes = row.notes { Text(notes) }
            if imported {
                Text("Imported record").font(.caption).foregroundStyle(.secondary)
                if let order = row.workOrder, let id = order.id { NavigationLink(order.title ?? "Work order") { OrderDetail(id: id) } }
            } else {
                Menu("Edit service record") {
                    Button("Title") { editing = .init(recordID: row.id, field: "title", title: "Service title", text: row.title) }
                    Button("Quantity") { editing = .init(recordID: row.id, field: "quantity", title: "Quantity", number: row.quantity) }
                    Button("Meter") { editing = .init(recordID: row.id, field: "meterReadingAtService", title: "Meter at service", number: row.meterReadingAtService) }
                    Button("Cost") { editing = .init(recordID: row.id, field: "cost", title: "Service cost", number: row.cost) }
                }
            }
        }
    }
    private func inspection(_ row: FleetInspection) -> some View {
        Section {
            Text(row.inspectionType + " inspection").font(.headline)
            DetailLine(title: "Date", value: dateLabel(row.inspectionDate))
            DetailLine(title: "Inspector", value: row.inspectorName)
            DetailLine(title: "Certificate", value: row.certificateNumber)
            if let expiry = row.expiryDate { DetailLine(title: "Expires", value: dateLabel(expiry)) }
            if let notes = row.notes { Text(notes) }
            Menu("Result · " + (row.passed ? "Passed" : "Failed")) {
                Button(row.passed ? "Mark failed" : "Mark passed") { Task {
                    guard !updating else { return }
                    updating = true; defer { updating = false }
                    do { try await persist(id: row.id, field: "passed", value: !row.passed, previous: row.passed) }
                    catch { self.error = error.localizedDescription }
                } }
            }.disabled(updating)
            Menu("Edit inspection") {
                Button("Inspector") { editing = .init(recordID: row.id, field: "inspectorName", title: "Inspector name", text: row.inspectorName) }
                Button("Certificate") { editing = .init(recordID: row.id, field: "certificateNumber", title: "Certificate number", text: row.certificateNumber) }
            }
        }
    }
    private func persist(id: String, field: String, value: Any, previous: Any) async throws {
        let path = base + (kind == .service ? "/maintenance/records" : "/inspections")
        do { try await session.api.change(path, "PATCH", ["id": id, field: value, "previous": previous]) }
        catch { if (error as? APIError)?.status == 409 { await load() }; throw error }
        session.revision += 1
        await load()
    }
    private func load() async {
        do {
            if kind == .service {
                let page: MaintenancePage = try await session.api.request(base + "/maintenance", query: [.init(name: "history", value: "all")])
                rows = (page.records ?? []).map { .service($0, imported: false) } + (page.importedRecords ?? []).map { .service($0, imported: true) }
            } else {
                let result: [FleetInspection] = try await session.api.request(base + "/inspections")
                rows = result.map(HistoryRow.inspection)
            }
            error = nil
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loaded = true
    }
}

private struct HistoryValueEditor: View {
    let edit: HistoryFieldEdit, save: (Any) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var value: String
    @State private var busy = false
    @State private var error: String?
    init(edit: HistoryFieldEdit, save: @escaping (Any) async throws -> Void) {
        self.edit = edit; self.save = save; _value = State(initialValue: edit.initial)
    }
    var body: some View {
        NavigationStack {
            Form {
                TextField(edit.title, text: $value).keyboardType(edit.numeric ? .decimalPad : .default)
                if let error { ErrorNotice(message: error) }
            }.navigationTitle(edit.title).navigationBarTitleDisplayMode(.inline).disabled(busy)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await submit() } }
                        .disabled(busy || (edit.field == "title" && value.trimmed.isEmpty)) }
                }
        }.interactiveDismissDisabled(busy)
    }
    private func submit() async {
        guard !busy else { return }
        var result: Any = NSNull()
        if !value.trimmed.isEmpty {
            if edit.numeric {
                guard let n = Double(value.trimmed), n.isFinite else { error = "Enter a valid number."; return }
                result = n
            } else { result = value.trimmed }
        }
        busy = true; defer { busy = false }
        do { try await save(result); dismiss() } catch { self.error = error.localizedDescription }
    }
}
