import SwiftUI

let repairStates = ["OPEN", "IN_PROGRESS", "RESOLVED", "CLOSED"]
let repairPriorities = ["LOW", "MEDIUM", "HIGH", "URGENT"]
let orderStates = ["SCHEDULED", "IN_PROGRESS", "COMPLETED", "CANCELLED"]

struct FleetAsset: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    var equipmentId: String?
    var label: String { [equipmentId, name].compactMap { $0 }.joined(separator: " · ") }
    init(_ asset: Asset) { id = asset.id; name = asset.name; equipmentId = asset.equipmentId }
}
struct IssueReading: Codable { let value: Double; let readingType: String }
struct RepairPart: Codable, Identifiable { let id: String; let name: String; let checked: Bool }
struct Repair: Codable, Identifiable {
    let id: String, title: String, status: String, urgency: String
    var asset: FleetAsset?, assetId: String?, description: String?, createdAt: String?, updatedAt: String?
    var reportedBy: Person?, meterReading: IssueReading?, parts: [RepairPart]?, comments: [IssueComment]?
    var reportedById: String?, reporterName: String?
    var reporter: String? { reportedBy?.fullName ?? reporterName }
    var closed: Bool { ["RESOLVED","CLOSED"].contains(status) }
}
struct ServiceLink: Decodable { let id: String, title: String, assetId: String }
struct RepairLink: Decodable { let issue: Repair }
struct RepairOrder: Decodable, Identifiable {
    let id: String, title: String, status: String, updatedAt: String, createdAt: String
    var importedServiceEntries: [ServiceLink]?, assignedTo: Person?
    var description: String?, descriptionFormat: [RepairNode]?, scheduledDate: String?, scheduledEndDate: String?
    var asset: FleetAsset?, issues: [RepairLink]?, estimatedCost: Double?, actualCost: Double?, estimatedDuration: Double?, actualDuration: Double?, assignedToId: String?
}
indirect enum RepairNode: Codable {
    case text(String)
    case element(String, [RepairNode])
    enum CodingKeys: String, CodingKey { case tag, children }
    init(from decoder: Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) { self = .text(text); return }
        let box = try decoder.container(keyedBy: CodingKeys.self)
        self = .element(try box.decode(String.self, forKey: .tag), try box.decode([RepairNode].self, forKey: .children))
    }
    func encode(to encoder: Encoder) throws {
        switch self {
        case .text(let text): var box = encoder.singleValueContainer(); try box.encode(text)
        case .element(let tag, let children):
            var box = encoder.container(keyedBy: CodingKeys.self)
            try box.encode(tag, forKey: .tag); try box.encode(children, forKey: .children)
        }
    }
}
struct OrderTarget: Decodable, Identifiable { let id: String, title: String }
struct FleetSchedule: Decodable, Identifiable {
    let id: String, title: String, type: String, nextDueDate: String, updatedAt: String
    let cycle: Int, isActive: Bool
    var intervalDays: Int?
    let tasks: [ServiceItem]
}
struct ServiceItem: Decodable, Identifiable {
    let id: String
    var title: String, description: String?, issueId: String?
}
struct MaintenancePage: Decodable {
    let schedules: [FleetSchedule]
    var records: [ServiceRecord]?, importedRecords: [ServiceRecord]?
}
struct FleetInspection: Decodable, Identifiable {
    let id: String, inspectionType: String, inspectionDate: String, passed: Bool
    var inspectorName: String?, certificateNumber: String?, expiryDate: String?, notes: String?
}
func reportInstant(_ value: String?) -> Date? {
    guard let value else { return nil }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions.insert(.withFractionalSeconds)
    return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
}


extension APIClient {
    func fleetRequests() async throws -> [AssetRequest] {
        enum Response: Decodable {
            case all([AssetRequest]), page(RequestPage)
            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let rows = try? container.decode([AssetRequest].self) { self = .all(rows) }
                else { self = .page(try container.decode(RequestPage.self)) }
            }
        }
        var page = 1, rows: [AssetRequest] = [], seen = Set<String>()
        while true {
            try Task.checkCancellation()
            let response: Response = try await request("api/asset-requests", query: [.init(name: "page", value: String(page)), .init(name: "pageSize", value: "100")])
            switch response {
            case .all(let complete): return complete
            case .page(let batch):
                rows += batch.items.filter { seen.insert($0.id).inserted }
                if batch.page < page || batch.page >= batch.totalPages { return rows }
                page = batch.page + 1
            }
        }
    }
    func change(_ path: String, _ method: String, _ body: [String: Any]? = nil, query: [URLQueryItem] = []) async throws {
        let _: MessageResponse = try await request(path, method: method, query: query, body: body)
    }
    func orderTargets(_ assetId: String) async throws -> [OrderTarget] {
        try await request("api/work-orders", query: [.init(name: "assetId", value: assetId), .init(name: "view", value: "issue-targets")])
    }
}
func fleetDay(_ date: Date) -> String { fleetCalendarFormatter().string(from: date) }
func fleetDate(_ value: String?) -> Date? { value.flatMap { fleetCalendarFormatter().date(from: String($0.prefix(10))) } }
private func fleetCalendarFormatter() -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter
}
struct FleetAssetPicker: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    let choose: (FleetAsset) -> Void
    @State private var search = ""
    @State private var page = 0
    @State private var pages = 1
    @State private var rows: [Asset] = []
    @State private var error: String?
    @State private var loading = true
    var body: some View {
        NavigationStack {
            List {
                if let error { ErrorNotice(message: error) { Task { await load(1) } } }
                ForEach(rows) { asset in Button { choose(FleetAsset(asset)); dismiss() } label: { AssetRow(asset: asset) }.accessibilityIdentifier("picker.asset.\(asset.id)") }
                if loading { ProgressView() }
                if !loading && rows.isEmpty && error == nil { Text("No matching assets").foregroundStyle(.secondary) }
                if page > 0 && page < pages && !loading { Button("Load more assets") { Task { await load(page + 1) } } }
            }.navigationTitle("Choose asset").searchable(text: $search, prompt: "Equipment ID, name or plate")
                .toolbar { Button("Cancel") { dismiss() } }
                .task(id: search) { do { try await Task.sleep(for: .milliseconds(200)); await load(1) } catch {} }
        }
    }
    private func load(_ number: Int) async {
        let term = search
        loading = true
        do {
            let result: AssetPage = try await session.api.request("api/assets", query: [.init(name: "page", value: String(number)), .init(name: "search", value: term), .init(name: "statuses", value: String(decoding: try JSONEncoder().encode(assetStatuses), as: UTF8.self))])
            guard search == term, !Task.isCancelled else { return }
            rows = number == 1 ? result.data : rows + result.data
            page = result.pagination.page; pages = result.pagination.totalPages; error = nil
        } catch { if search == term && !Task.isCancelled { self.error = error.localizedDescription } }
        if search == term { loading = false }
    }
}
struct FleetChoices: View {
    let label: String, choices: [String]
    @Binding var value: String
    var all: Bool = false
    var body: some View { Picker(label, selection: $value) {
        if all { Text("All").tag("") }
        ForEach(choices, id: \.self) { Text(displayName($0)).tag($0) }
    } }
}

struct ReportCorrection {
    var person: String, guest: String, date: Date, reading: String, unit: String
    init(_ row: Repair) {
        person = row.reportedById ?? row.reportedBy?.id ?? ""
        guest = row.reporterName ?? ""
        date = reportInstant(row.createdAt) ?? Date()
        reading = row.meterReading.map { String($0.value) } ?? ""
        unit = row.meterReading?.readingType ?? "HOURS"
    }
    func changes(from row: Repair) throws -> [String: Any] {
        var body: [String: Any] = [:]
        if person != (row.reportedById ?? row.reportedBy?.id ?? "") || (person.isEmpty && guest != (row.reporterName ?? "")) {
            body["reportedById"] = person.isEmpty ? NSNull() as Any : person
            body["reporterName"] = person.isEmpty ? guest.trimmed : NSNull() as Any
        }
        if let original = reportInstant(row.createdAt), date != original {
            body["reportedAt"] = ISO8601DateFormatter().string(from: date)
        }
        if row.meterReading != nil || !reading.trimmed.isEmpty {
            guard let value = Double(reading.trimmed), value.isFinite, value >= 0 else {
                throw APIError(message: "Enter a meter reading of zero or more.")
            }
            if value != row.meterReading?.value || unit != row.meterReading?.readingType {
                body["meterReading"] = ["readingType": unit, "value": value] as [String: Any]
            }
        }
        return body
    }
}
