import Foundation

let vendorTypes = ["SUPPLY_AND_INSTALLATION", "SUPPLY", "INSTALLATION"]
struct VendorCategory: Codable, Identifiable { let id: String; let name: String; var isActive: Bool? }
struct VendorTag: Codable, Identifiable { let id: String; let name: String }
struct VendorTagAssignment: Codable { let tag: VendorTag }
struct VendorProject: Codable, Identifiable { let id: String; let title: String; var status: String? }
struct VendorProjectLink: Codable { let project: VendorProject }
struct VendorReview: Codable, Identifiable {
    let id: String
    let overallRating: Double
    var reviewerName: String?
    var projectName: String?
    var comments: String?
    var createdAt: String?
}
struct VendorContact: Codable, Identifiable {
    var id: String?
    var firstName: String
    var lastName: String
    var email: String?
    var phone: String?
    var position: String?
    var notes: String?
    var isPrimary: Bool?
    var isBilling: Bool?
    var fullName: String { "\(firstName) \(lastName)".trimmed }
}
struct Vendor: Codable, Identifiable {
    let id: String
    var name: String
    var companyName: String
    var type: String
    var isActive: Bool
    var email: String?
    var phone: String?
    var address: String?
    var city: String?
    var state: String?
    var zipCode: String?
    var website: String?
    var licenseNumber: String?
    var insuranceInfo: String?
    var categoryId: String?
    var category: VendorCategory?
    var scopeOfWork: String?
    var paymentTerms: String?
    var contractStartDate: String?
    var contractEndDate: String?
    var notes: String?
    var averageRating: Double?
    var primaryContact: VendorContact?
    var contacts: [VendorContact]?
    var tags: [VendorTag]?
    var serviceTags: [VendorTagAssignment]?
    var projects: [VendorProject]?
    var projectVendors: [VendorProjectLink]?
    var reviews: [VendorReview]?
    var location: String { [city, state].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: ", ") }
    var allTags: [VendorTag] { tags ?? serviceTags?.map(\.tag) ?? [] }
    var allProjects: [VendorProject] { projects ?? projectVendors?.map(\.project) ?? [] }
    var rating: Double? {
        if let averageRating { return averageRating }
        guard let reviews, !reviews.isEmpty else { return nil }
        return reviews.map(\.overallRating).reduce(0, +) / Double(reviews.count)
    }
}
struct VendorComment: Codable, Identifiable {
    let id: String
    let content: String
    var createdAt: String?
    var isPrivate: Bool?
    var isPinned: Bool?
    var author: Person?
    var replies: [VendorComment]?
}
struct VendorDeletion: Decodable { let message: String; var vendor: Vendor? }

struct VendorDraft {
    var name = "", companyName = "", email = "", phone = "", address = "", city = "", state = "", zipCode = ""
    var website = "", licenseNumber = "", insuranceInfo = "", scopeOfWork = "", paymentTerms = "", notes = "", categoryId = ""
    var type = "SUPPLY_AND_INSTALLATION"
    var isActive = true
    var contractStartDate: String?
    var contractEndDate: String?
    init(_ vendor: Vendor? = nil) {
        guard let vendor else { return }
        name = vendor.name; companyName = vendor.companyName; type = vendor.type; isActive = vendor.isActive
        email = vendor.email ?? ""; phone = vendor.phone ?? ""; address = vendor.address ?? ""; city = vendor.city ?? ""; state = vendor.state ?? ""; zipCode = vendor.zipCode ?? ""
        website = vendor.website ?? ""; licenseNumber = vendor.licenseNumber ?? ""; insuranceInfo = vendor.insuranceInfo ?? ""
        scopeOfWork = vendor.scopeOfWork ?? ""; paymentTerms = vendor.paymentTerms ?? ""; notes = vendor.notes ?? ""; categoryId = vendor.categoryId ?? vendor.category?.id ?? ""
        contractStartDate = vendor.contractStartDate; contractEndDate = vendor.contractEndDate
    }
    var body: [String: Any] {
        var result: [String: Any] = ["name": name.trimmed, "companyName": companyName.trimmed, "type": type, "isActive": isActive]
        for (key, value) in ["email": email, "phone": phone, "address": address, "city": city, "state": state, "zipCode": zipCode, "website": website, "licenseNumber": licenseNumber, "insuranceInfo": insuranceInfo, "scopeOfWork": scopeOfWork, "paymentTerms": paymentTerms, "notes": notes, "categoryId": categoryId] { result[key] = value.trimmed.isEmpty ? NSNull() : value.trimmed as Any }
        // The existing PUT API clears dates when absent; preserve them during basic edits.
        result["contractStartDate"] = contractStartDate as Any? ?? NSNull()
        result["contractEndDate"] = contractEndDate as Any? ?? NSNull()
        return result
    }
}

/// Contract boundaries are calendar dates, not events in the device's time zone.
func calendarDateLabel(_ value: String?, locale: Locale = .current) -> String {
    guard let value, value.count >= 10 else { return "—" }
    let parser = DateFormatter()
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.calendar = Calendar(identifier: .gregorian)
    parser.timeZone = TimeZone(secondsFromGMT: 0)
    parser.dateFormat = "yyyy-MM-dd"
    parser.isLenient = false
    guard let date = parser.date(from: String(value.prefix(10))) else { return "—" }
    let display = DateFormatter()
    display.locale = locale
    display.calendar = Calendar(identifier: .gregorian)
    display.timeZone = TimeZone(secondsFromGMT: 0)
    display.dateStyle = .medium
    return display.string(from: date)
}
