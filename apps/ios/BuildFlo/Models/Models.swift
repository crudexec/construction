import Foundation

struct Company: Codable { let id: String; let name: String; var currency: String? }
struct Person: Codable { var id: String?; var firstName: String; var lastName: String; var fullName: String { "\(firstName) \(lastName)" } }
struct User: Codable { let id: String; let email: String; let firstName: String; let lastName: String; let role: String; let company: Company }
struct LoginResponse: Codable { let token: String; let user: User }
struct NamedRecord: Codable { var id: String?; var name: String?; var title: String? }
struct StatusDefinition: Codable { let id: String; let name: String; var baseStatus: String?; var isActive: Bool? }
struct AssetType: Codable, Identifiable { let key: String; let name: String; var isActive: Bool?; var id: String { key } }
struct Pagination: Codable { let page: Int; let pageSize: Int; let total: Int; let totalPages: Int }
struct AssetPage: Codable { let data: [Asset]; let pagination: Pagination }
struct Counts: Codable { var requests: Int?; var issues: Int? }
struct Asset: Codable, Identifiable {
    let id: String
    var name: String
    var type: String
    var status: String
    var equipmentId: String?
    var category: String?
    var description: String?
    var serialNumber: String?
    var make: String?
    var model: String?
    var year: Int?
    var vin: String?
    var licensePlate: String?
    var currentLocation: String?
    var currentProject: NamedRecord?
    var currentYard: NamedRecord?
    var currentAssignee: Person?
    var hours: Double?
    var purchaseCost: Double?
    var purchaseDate: String?
    var warrantyExpiry: String?
    var notes: String?
    var statusDefinitionId: String?
    var statusDefinition: StatusDefinition?
    var attachments: [Attachment]?
    var maintenanceRecords: [ServiceRecord]?
    var _count: Counts?
    var pendingRequestCount: Int?
    var identifier: String { equipmentId?.isEmpty == false ? equipmentId! : "No equipment ID" }
    var location: String { currentProject?.title ?? currentYard?.name ?? currentLocation ?? "Location not set" }
    var statusTitle: String { statusDefinition?.name ?? displayName(status) }
    var symbol: String { switch type { case "VEHICLE": return "truck.box"; case "TOOL": return "wrench.and.screwdriver"; case "TECHNOLOGY": return "desktopcomputer"; default: return "shippingbox" } }
}
struct FileSource: Codable { let id: String; let title: String; let kind: String }
struct Attachment: Codable, Identifiable { let id: String; var source: FileSource?; var category: String?; let fileName: String; let fileSize: Int; let mimeType: String; let url: String; var createdAt: String? }
struct ServiceRecord: Codable, Identifiable { let id: String; var description: String?; var type: String?; var performedDate: String?; var cost: Double?; var notes: String?
    var title: String?, serviceType: String?, quantity: Double?, quantityUnit: String?, meterReadingAtService: Double?
    var performedBy: Person?, recordedByName: String?, workOrder: NamedRecord?
    var label: String { title ?? description ?? displayName(type ?? "Service") }
}
struct MeterReading: Codable, Identifiable { let id: String; let readingType: String; let value: Double; let recordedAt: String; var notes: String? }
struct Issue: Codable, Identifiable { let id: String; let title: String; var description: String?; let status: String; let urgency: String; var createdAt: String?; var reportedBy: Person?; var meterReading: MeterReading?; var comments: [IssueComment]? }
struct IssueComment: Codable, Identifiable { let id: String; let content: String; var createdAt: String?; var author: Person? }
struct AssetRequest: Codable, Identifiable { let id: String; let purpose: String; let status: String; var startDate: String?; var endDate: String?; var notes: String?; var requester: Person?; var createdAt: String?, project: NamedRecord?, asset: FleetAsset? }
extension AssetRequest {
    func canApprove(role: String?, assetStatus: String) -> Bool {
        role == "ADMIN" && status == "PENDING" && assetStatus == "AVAILABLE"
    }
}
struct RequestPage: Codable { let items: [AssetRequest]; let total: Int; let page: Int; let totalPages: Int }

func displayName(_ value: String) -> String {
    switch value { case "UNDER_MAINTENANCE": return "Maintenance"; case "LOST_DAMAGED": return "Lost / damaged"; default: return value.replacingOccurrences(of: "_", with: " ").lowercased().capitalized }
}
func dateLabel(_ value: String?) -> String {
    guard let value else { return "—" }
    let fractional = ISO8601DateFormatter(); fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    guard let date = fractional.date(from: value) ?? ISO8601DateFormatter().date(from: value) else { return String(value.prefix(10)) }
    return date.formatted(date: .abbreviated, time: .omitted)
}
extension String { var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) } }
let assetStatuses = ["AVAILABLE", "IN_USE", "UNDER_MAINTENANCE", "RETIRED", "LOST_DAMAGED"]
