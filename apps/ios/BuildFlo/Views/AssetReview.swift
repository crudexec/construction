import SwiftUI

private enum ReviewColumn: String, CaseIterable, Identifiable {
    case equipmentId, name, type, category, status, location, hours, cost, licensePlate, makeModel, assignee
    var id: String { rawValue }
    var label: String {
        switch self { case .equipmentId: return "Equipment ID"; case .cost: return "Purchase price"; case .licensePlate: return "License plate"; case .makeModel: return "Make / model"; default: return rawValue.capitalized }
    }
    func value(_ asset: Asset, currency: String) -> String {
        switch self {
        case .equipmentId: return asset.identifier
        case .name: return asset.name
        case .type: return displayName(asset.type)
        case .category: return asset.category ?? "—"
        case .status: return asset.statusTitle
        case .location: return asset.location
        case .hours: return asset.hours?.formatted() ?? "—"
        case .cost: return asset.purchaseCost?.formatted(.currency(code: currency)) ?? "—"
        case .licensePlate: return asset.licensePlate ?? "—"
        case .makeModel: return [asset.make, asset.model, asset.year.map(String.init)].compactMap { $0 }.joined(separator: " ")
        case .assignee: return asset.currentAssignee?.fullName ?? "—"
        }
    }
}
private struct ReviewLayout: Codable, Equatable {
    var visible = ["equipmentId","name","type","hours","cost","licensePlate"]
    var widths: [String: Double] = [:]
}
struct AssetReview: View {
    @EnvironmentObject private var session: SessionStore
    @State private var rows: [Asset] = []
    @State private var selected = Set<String>()
    @State private var search = ""
    @State private var page = 1
    @State private var pages = 1
    @State private var total = 0
    @State private var filters = AssetFilters()
    @State private var layout = ReviewLayout()
    @State private var showColumns = false
    @State private var showFilters = false
    @State private var bulk = false
    @State private var loading = true
    @State private var error: String?
    private var key: String { "fleet.review." + (session.user?.id ?? "") + "." + (session.user?.company.id ?? "") }
    private var columns: [ReviewColumn] { ReviewColumn.allCases.filter { layout.visible.contains($0.rawValue) } }
    private var queryKey: String { search + filters.query.description }
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button("Filters") { showFilters = true }; Button("Columns") { showColumns = true }; Spacer()
                Button("Edit \(selected.count)") { bulk = true }.disabled(selected.isEmpty)
            }.padding(.horizontal)
            if let error { ErrorNotice(message: error) { Task { await load() } }.padding(.horizontal) }
            if loading { ProgressView().frame(maxWidth: .infinity) }
            GeometryReader { viewport in
                ScrollView([.horizontal,.vertical]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        Button { if rows.allSatisfy({selected.contains($0.id)}) { selected.subtract(rows.map(\.id)) } else { selected.formUnion(rows.map(\.id)) } } label: { Image(systemName: !rows.isEmpty && rows.allSatisfy({selected.contains($0.id)}) ? "checkmark.square.fill" : "square") }.frame(width: 44).accessibilityLabel("Select page")
                        ForEach(columns) { column in Button {
                            filters.direction = filters.sort == column.id && filters.direction == "asc" ? "desc" : "asc"; filters.sort = column.id
                        } label: { HStack { Text(column.label); if filters.sort == column.id { Image(systemName: filters.direction == "asc" ? "chevron.up" : "chevron.down") } } }.frame(width: layout.widths[column.id] ?? 148, alignment: .leading) }
                    }.font(.subheadline.bold()).frame(minHeight: 44)
                    ForEach(rows) { asset in
                        Divider()
                        HStack(spacing: 0) {
                            Button { if !selected.insert(asset.id).inserted { selected.remove(asset.id) } } label: { Image(systemName: selected.contains(asset.id) ? "checkmark.square.fill" : "square") }.frame(width: 44, height: 44).accessibilityLabel("Select \(asset.name)")
                            ForEach(columns) { column in Text(column.value(asset, currency: session.user?.company.currency ?? "USD")).frame(width: layout.widths[column.id] ?? 148, alignment: .leading) }
                        }
                    }
                }.padding(.horizontal, 6)
                .frame(minWidth: viewport.size.width, minHeight: viewport.size.height, alignment: .topLeading)
                }
            }
            if !loading && rows.isEmpty && error == nil { Text("No matching assets").frame(maxWidth: .infinity) }
            HStack { Button("Previous") { page -= 1 }.disabled(page <= 1 || loading); Spacer(); Text("\(page) / \(pages) · \(total) assets").font(.caption); Spacer(); Button("Next") { page += 1 }.disabled(page >= pages || loading) }.padding()
        }.navigationTitle("Asset review").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Name, equipment ID or license plate")
        .onAppear { if let data = UserDefaults.standard.data(forKey: key), let saved = try? JSONDecoder().decode(ReviewLayout.self, from: data) { layout = saved } }
        .onChange(of: queryKey) { _,_ in page = 1; selected.removeAll() }
        .task(id: queryKey + "#\(page)#\(session.revision)") { do { try await Task.sleep(for: .milliseconds(200)); await load() } catch {} }
        .sheet(isPresented: $showFilters) { AssetFilterView(value: $filters) }
        .sheet(isPresented: $bulk) { BulkAssetForm(ids: selected.sorted()) { selected.removeAll(); session.revision += 1 } }
        .onChange(of: layout) { _, value in UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key) }
        .sheet(isPresented: $showColumns) {
            NavigationStack { Form { ForEach(ReviewColumn.allCases) { column in
                Toggle(column.label, isOn: Binding(get: { layout.visible.contains(column.id) }, set: { enabled in
                    if enabled { layout.visible.append(column.id) } else if layout.visible.count > 1 { layout.visible.removeAll { $0 == column.id } }
                }))
                if layout.visible.contains(column.id) { Stepper("Width · \(Int(layout.widths[column.id] ?? 148)) pt", value: Binding(get: { layout.widths[column.id] ?? 148 }, set: { layout.widths[column.id] = $0 }), in: 84...396, step: 12) }
            } }.navigationTitle("Columns").toolbar { Button("Done") { showColumns = false } } }
        }
    }
    private func load() async {
        loading = true
        do {
            let result: AssetPage = try await session.api.request("api/assets", query: filters.query + [.init(name: "page", value: String(page)), .init(name: "search", value: String(search.prefix(200)))])
            try Task.checkCancellation()
            rows = result.data; pages = result.pagination.totalPages; total = result.pagination.total; page = result.pagination.page; error = nil
        } catch { guard !Task.isCancelled else { return }; self.error = error.localizedDescription }
        loading = false
    }
}

private struct BulkAssetForm: View {
    let ids: [String], saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var type = ""
    @State private var category = ""
    @State private var setCategory = false
    @State private var status = ""
    @State private var location = "unchanged"
    @State private var types: [AssetType] = []
    @State private var definitions: [StatusDefinition] = []
    @State private var projects: [NamedRecord] = []
    @State private var yards: [NamedRecord] = []
    @State private var error: String?
    @State private var busy = false
    private var changes: [String: Any] {
        var fields: [String: Any] = [:]
        if !type.isEmpty { fields["type"] = type }
        if setCategory { fields["category"] = category.trimmed.isEmpty ? NSNull() as Any : category.trimmed }
        if !status.isEmpty {
            let definition = definitions.first { $0.id == status }
            fields["status"] = definition?.baseStatus ?? status
            fields["statusDefinitionId"] = definition?.id as Any? ?? NSNull()
        }
        if location != "unchanged" {
            fields["currentProjectId"] = location.hasPrefix("job:") ? String(location.dropFirst(4)) as Any : NSNull()
            fields["currentYardId"] = location.hasPrefix("yard:") ? String(location.dropFirst(5)) as Any : NSNull()
        }
        return fields
    }
    var body: some View {
        NavigationStack { Form {
            Picker("Type", selection: $type) { Text("Keep current").tag(""); ForEach(types.filter { $0.isActive != false }) { Text($0.name).tag($0.key) } }
            Toggle("Change category", isOn: $setCategory)
            if setCategory { TextField("Category (blank to clear)", text: $category) }
            Picker("Status", selection: $status) { Text("Keep current").tag(""); ForEach(assetStatuses, id: \.self) { Text(displayName($0)).tag($0) }; ForEach(definitions, id: \.id) { Text($0.name).tag($0.id) } }
            Picker("Location", selection: $location) { Text("Keep current").tag("unchanged"); Text("Clear location").tag(""); ForEach(projects, id: \.id) { item in if let id = item.id { Text(item.title ?? id).tag("job:" + id) } }; ForEach(yards, id: \.id) { item in if let id = item.id { Text(item.name ?? id).tag("yard:" + id) } } }
            if let error { ErrorNotice(message: error) { Task { await options() } } }
        }.navigationTitle(ids.count == 1 ? "Edit 1 asset" : "Edit \(ids.count) assets").toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Apply") { Task {
                busy = true; defer { busy = false }
                do { try await session.api.change("api/assets","PATCH",["assetIds":ids,"changes":changes]); saved(); dismiss() } catch { self.error = error.localizedDescription }
            } }.disabled(changes.isEmpty) }
        }.disabled(busy).task { await options() } }
    }
    private func options() async { do {
        types = try await session.api.assetTypes()
        definitions = try await session.api.request("api/asset-statuses")
        projects = try await session.api.request("api/project")
        yards = try await session.api.request("api/asset-yards"); error = nil
    } catch { self.error = error.localizedDescription } }
}
