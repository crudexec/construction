import SwiftUI

struct VendorBrowser: View {
    @EnvironmentObject private var session: SessionStore
    @State private var vendors: [Vendor] = []
    @State private var selected: String? = CommandLine.arguments.contains("--demo-vendor-detail") ? "demo-vendor-north" : nil
    @State private var search = ""
    @State private var type = ""
    @State private var activity = "all"
    @State private var category = ""
    @State private var loading = false
    @State private var loaded = false
    @State private var error: String?
    @State private var showFilters = false
    @State private var showCreate = false
    @State private var showAccount = false
    @State private var notice: String?
    private var filtered: [Vendor] {
        vendors.filter { vendor in
            (type.isEmpty || vendor.type == type) && (category.isEmpty || vendor.category?.id == category) &&
            (activity == "all" || vendor.isActive == (activity == "active")) &&
            (search.trimmed.isEmpty || [vendor.companyName, vendor.name, vendor.email ?? "", vendor.phone ?? "", vendor.category?.name ?? ""].joined(separator: " ").localizedCaseInsensitiveContains(search.trimmed))
        }
    }
    private var categories: [VendorCategory] {
        Dictionary(vendors.compactMap(\.category).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                Section {
                    if session.isDemo { Label("Demo vendors · sample data", systemImage: "testtube.2").font(.caption).foregroundStyle(.secondary) }
                    if loaded { Text("\(filtered.count) \(filtered.count == 1 ? "vendor" : "vendors")").font(.subheadline.weight(.semibold)) }
                }
                if let error { ErrorNotice(message: error) { Task { await load() } } }
                ForEach(filtered) { vendor in
                    NavigationLink(value: vendor.id) { VendorRow(vendor: vendor) }.accessibilityIdentifier("vendor.\(vendor.id)")
                }
                if loading { ProgressView("Loading vendors…") }
                if loaded && filtered.isEmpty && !loading && error == nil {
                    ContentUnavailableView("No vendors found", systemImage: "building.2", description: Text("Try another search or add a vendor to your company directory."))
                    if !vendors.isEmpty { Button("Reset search and filters") { search = ""; type = ""; category = ""; activity = "all" } }
                }
            }.listStyle(.insetGrouped).navigationTitle("Vendors")
                .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Company, contact or trade")
                .navigationSplitViewColumnWidth(min: 310, ideal: 390, max: 480)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button { showAccount = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("Account") }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button { showFilters = true } label: { Image(systemName: type.isEmpty && category.isEmpty && activity == "all" ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }.accessibilityLabel("Filter vendors")
                        Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add vendor")
                    }
                }.refreshable { await load() }
        } detail: {
            NavigationStack {
                if let selected { VendorDetailView(vendorId: selected) { message in self.selected = nil; notice = message }.id(selected) }
                else { ContentUnavailableView("Your vendor directory", systemImage: "building.2", description: Text("Select a vendor to see contacts, business information and team comments.")) }
            }
        }.navigationSplitViewStyle(.balanced)
            .task(id: session.revision) { await load() }
            .sheet(isPresented: $showCreate) { VendorEditor(vendor: nil) { id in selected = id; session.revision += 1 } }
            .sheet(isPresented: $showAccount) { AccountView() }
            .sheet(isPresented: $showFilters) { VendorFilters(type: $type, activity: $activity, category: $category, categories: categories) }
            .alert("Vendor updated", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") { notice = nil } } message: { Text(notice ?? "") }
    }
    private func load() async {
        loading = true; error = nil
        do {
            let result: [Vendor] = try await session.api.request("api/vendors")
            try Task.checkCancellation()
            vendors = result.sorted { $0.companyName.localizedStandardCompare($1.companyName) == .orderedAscending }; loaded = true
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
}
struct VendorRow: View {
    let vendor: Vendor
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "building.2").font(.title2).foregroundStyle(.tint).frame(width: 32).padding(.top, 4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(vendor.companyName).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(vendor.name).font(.subheadline).foregroundStyle(.secondary)
                Text(vendor.category?.name ?? displayName(vendor.type)).font(.caption).foregroundStyle(.secondary)
                Label(vendor.isActive ? "Active" : "Inactive", systemImage: vendor.isActive ? "checkmark.circle" : "pause.circle").font(.caption)
            }
        }.padding(.vertical, 6)
    }
}
private struct VendorFilters: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var type: String
    @Binding var activity: String
    @Binding var category: String
    let categories: [VendorCategory]
    @State private var draftType = ""
    @State private var draftActivity = "all"
    @State private var draftCategory = ""
    var body: some View {
        NavigationStack {
            Form {
                Picker("Activity", selection: $draftActivity) { Text("All vendors").tag("all"); Text("Active").tag("active"); Text("Inactive").tag("inactive") }
                Picker("Type", selection: $draftType) { Text("All types").tag(""); ForEach(vendorTypes, id: \.self) { Text(displayName($0)).tag($0) } }
                Picker("Trade", selection: $draftCategory) { Text("All trades").tag(""); ForEach(categories) { Text($0.name).tag($0.id) } }
                Button("Reset filters") { draftType = ""; draftActivity = "all"; draftCategory = "" }
            }.navigationTitle("Vendor filters").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Apply") { type = draftType; activity = draftActivity; category = draftCategory; dismiss() }.fontWeight(.semibold) }
                }.onAppear { draftType = type; draftActivity = activity; draftCategory = category }
        }
    }
}
