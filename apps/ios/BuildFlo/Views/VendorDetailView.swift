import SwiftUI

struct VendorDetailView: View {
    let vendorId: String
    let removed: (String) -> Void
    @EnvironmentObject private var session: SessionStore
    @State private var vendor: Vendor?
    @State private var error: String?
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var deleting = false
    var body: some View {
        Group {
            if let vendor {
                List {
                    Section {
                        if session.isDemo { Label("Demo vendor · sample data", systemImage: "testtube.2").font(.caption).foregroundStyle(.secondary) }
                        VStack(alignment: .leading, spacing: 10) {
                            Label(vendor.isActive ? "Active vendor" : "Inactive vendor", systemImage: vendor.isActive ? "checkmark.circle" : "pause.circle").font(.caption)
                            Text(vendor.companyName).font(.title2.bold()).textSelection(.enabled)
                            Text(vendor.category?.name ?? displayName(vendor.type)).foregroundStyle(.secondary)
                            if !vendor.location.isEmpty { Label(vendor.location, systemImage: "mappin.and.ellipse").font(.subheadline).foregroundStyle(.secondary) }
                        }.padding(.vertical, 10)
                    }
                    if let error { ErrorNotice(message: error) { Task { await load() } } }
                    Section("Contact") {
                        DetailLine(title: "Name", value: vendor.name)
                        ContactLink(value: vendor.phone, kind: .phone)
                        ContactLink(value: vendor.email, kind: .email)
                        ContactLink(value: vendor.website, kind: .website)
                        DetailLine(title: "Address", value: [vendor.address, vendor.city, vendor.state, vendor.zipCode].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
                    }
                    Section("Team") {
                        NavigationLink { VendorContactsView(vendorId: vendor.id) } label: { Label("Contacts", systemImage: "person.2"); Spacer(); Text("\(vendor.contacts?.count ?? 0)").foregroundStyle(.secondary) }.accessibilityIdentifier("vendor.contacts")
                        NavigationLink { VendorCommentsView(vendorId: vendor.id) } label: { Label("Comments", systemImage: "bubble.left.and.bubble.right") }.accessibilityIdentifier("vendor.comments")
                    }
                    if !vendor.allTags.isEmpty { Section("Services") { ForEach(vendor.allTags) { Text($0.name) } } }
                    Section("Business information") {
                        DetailLine(title: "Type", value: displayName(vendor.type)); DetailLine(title: "License", value: vendor.licenseNumber)
                        DetailLine(title: "Insurance", value: vendor.insuranceInfo); DetailLine(title: "Payment terms", value: vendor.paymentTerms)
                        DetailLine(title: "Contract starts", value: calendarDateLabel(vendor.contractStartDate)); DetailLine(title: "Contract ends", value: calendarDateLabel(vendor.contractEndDate))
                    }
                    if let scope = vendor.scopeOfWork, !scope.isEmpty { Section("Scope of work") { Text(scope).textSelection(.enabled) } }
                    if let notes = vendor.notes, !notes.isEmpty { Section("Notes") { Text(notes).textSelection(.enabled) } }
                    Section("Projects") {
                        if vendor.allProjects.isEmpty { Text("No projects assigned").foregroundStyle(.secondary) }
                        ForEach(vendor.allProjects) { project in VStack(alignment: .leading, spacing: 6) { Text(project.title).font(.headline); if let status = project.status { Text(displayName(status)).font(.caption).foregroundStyle(.secondary) } } }
                    }
                    Section("Reviews") {
                        if let rating = vendor.rating { Label("\(rating.formatted(.number.precision(.fractionLength(1)))) out of 5", systemImage: "star") }
                        if vendor.reviews?.isEmpty != false { Text("No reviews yet").foregroundStyle(.secondary) }
                        ForEach(vendor.reviews ?? []) { review in VStack(alignment: .leading, spacing: 6) { Text(review.reviewerName ?? "Team review").font(.headline); Text("\(review.overallRating.formatted()) out of 5").font(.caption); if let comments = review.comments { Text(comments) } } }
                    }
                    if !session.isDemo {
                        Section { Link("More vendor tools on the web", destination: session.api.endpoint("dashboard/vendors/\(vendor.id)")) } footer: { Text("Contracts, procurement, files and portal access are available in BuildFlo on the web.") }
                    }
                    Section {
                        Button(deleting ? "Removing…" : "Remove vendor", role: .destructive) { confirmDelete = true }.disabled(deleting)
                    } footer: { Text("Vendors with linked projects, reviews or milestones are made inactive instead of deleted.") }
                }.refreshable { await load() }
            } else if let error { ContentUnavailableView { Label("Couldn't load vendor", systemImage: "wifi.exclamationmark") } description: { Text(error) } actions: { Button("Try again") { Task { await load() } } } }
            else { ProgressView("Loading vendor…") }
        }.navigationTitle("Vendor details").navigationBarTitleDisplayMode(.inline)
            .toolbar { if vendor != nil { ToolbarItem(placement: .topBarTrailing) { Button("Edit") { editing = true }.disabled(deleting).accessibilityIdentifier("vendor.edit") } } }
            .task(id: session.revision) { await load() }
            .sheet(isPresented: $editing) { if let vendor { VendorEditor(vendor: vendor) { _ in session.revision += 1 } } }
            .confirmationDialog("Remove this vendor?", isPresented: $confirmDelete, titleVisibility: .visible) { Button("Remove vendor", role: .destructive) { Task { await remove() } } } message: { Text("Linked vendors will be made inactive. Other vendors will be permanently deleted.") }
    }
    private func load() async {
        do { let value: Vendor = try await session.api.request("api/vendors/\(vendorId)"); try Task.checkCancellation(); vendor = value; error = nil }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
    private func remove() async {
        deleting = true
        do { let result: VendorDeletion = try await session.api.request("api/vendors/\(vendorId)", method: "DELETE"); removed(result.message); session.revision += 1 }
        catch { self.error = error.localizedDescription }
        deleting = false
    }
}
struct ContactLink: View {
    enum Kind { case phone, email, website }
    let value: String?
    let kind: Kind
    private var url: URL? {
        guard let text = value?.trimmed, !text.isEmpty else { return nil }
        switch kind {
        case .phone: return URL(string: "tel:" + text.filter { $0.isNumber || $0 == "+" })
        case .email: var parts = URLComponents(); parts.scheme = "mailto"; parts.path = text; return parts.url
        case .website:
            guard let url = URL(string: text.contains("://") ? text : "https://" + text), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }; return url
        }
    }
    var body: some View {
        if let value, !value.isEmpty {
            if let url { Link(destination: url) { Label(value, systemImage: kind == .phone ? "phone" : kind == .email ? "envelope" : "globe").fixedSize(horizontal: false, vertical: true) } }
            else { Text(value).textSelection(.enabled) }
        }
    }
}
