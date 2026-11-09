import SwiftUI

struct AssetFilters: Equatable {
    var statuses = Set(assetStatuses.filter { $0 != "RETIRED" })
    var type = "", category = "", sort = "equipmentId"
    var query: [URLQueryItem] { [.init(name: "statuses", value: String(data: try! JSONEncoder().encode(statuses.sorted()), encoding: .utf8)), .init(name: "sortField", value: sort), .init(name: "sortDirection", value: "asc")] + (type.isEmpty ? [] : [.init(name: "type", value: type)]) + (category.isEmpty ? [] : [.init(name: "category", value: category)]) }
}
struct AssetBrowser: View {
    @EnvironmentObject private var session: SessionStore
    @State private var assets: [Asset] = []
    @State private var selected: String? = {
        #if DEBUG
        return CommandLine.arguments.contains("--demo-detail") ? "demo-excavator" : nil
        #else
        return nil
        #endif
    }()
    @State private var search = ""
    @State private var filters = AssetFilters()
    @State private var page = 0
    @State private var total = 0
    @State private var pages = 1
    @State private var generation = 0
    @State private var loading = false
    @State private var loaded = false
    @State private var error: String?
    @State private var showFilters = false
    @State private var showAccount = false
    @State private var showCreate = false
    private var queryKey: String { search + filters.query.description + String(session.revision) }
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                Section {
                    if session.isDemo { Label("Demo assets · sample data", systemImage: "testtube.2").font(.caption).foregroundStyle(.secondary) }
                    if loaded { Text("\(total) \(total == 1 ? "asset" : "assets")").font(.subheadline.weight(.semibold)) }
                    if !filters.statuses.contains("RETIRED") { Text("Retired assets hidden. Change this in Filters.").font(.caption).foregroundStyle(.secondary) }
                }
                if let error { Section { ErrorNotice(message: error) { Task { await load(reset: page == 0) } } } }
                ForEach(assets) { asset in NavigationLink(value: asset.id) { AssetRow(asset: asset) }.accessibilityIdentifier("asset.\(asset.id)") }
                if loading { HStack { Spacer(); ProgressView("Loading assets…"); Spacer() } }
                if loaded && assets.isEmpty && error == nil && !loading {
                    ContentUnavailableView("No assets found", systemImage: "shippingbox", description: Text("Try another search or change your filters."))
                    Button("Reset search and filters") { search = ""; filters = AssetFilters() }
                }
                if !assets.isEmpty && page < pages { Button("Load more assets") { Task { await load(reset: false) } }.disabled(loading).frame(minHeight: 44).accessibilityIdentifier("assets.more") }
            }.listStyle(.insetGrouped).navigationTitle("Assets")
                .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Equipment ID or asset name")
                .navigationSplitViewColumnWidth(min: 310, ideal: 390, max: 480)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button { showAccount = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("Account") }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button { showFilters = true } label: { Image(systemName: filters == AssetFilters() ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }.accessibilityLabel("Filters")
                        Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add asset")
                    }
                }
                .refreshable { await load(reset: true) }
        } detail: {
            NavigationStack { if let selected { AssetDetailView(assetId: selected, deleted: { self.selected = nil }).id(selected) } else { ContentUnavailableView("Your fleet, in view", systemImage: "shippingbox", description: Text("Select an asset to see its details, requests and service history.")) } }
        }
        .navigationSplitViewStyle(.balanced)
        .task(id: queryKey) {
            do { try await Task.sleep(for: .milliseconds(300)); try Task.checkCancellation(); await load(reset: true) } catch { }
        }
        .sheet(isPresented: $showFilters) { AssetFilterView(value: $filters) }
        .sheet(isPresented: $showAccount) { AccountView() }
        .sheet(isPresented: $showCreate) { AssetEditor(asset: nil) { id in selected = id; session.revision += 1 } }
    }
    private func load(reset: Bool) async {
        if !reset && loading { return }
        if reset { generation += 1; assets = []; page = 0; loaded = false }
        let version = generation; loading = true; error = nil
        do {
            let response: AssetPage = try await session.api.request("api/assets", query: filters.query + [.init(name: "page", value: String(reset ? 1 : page + 1)), .init(name: "pageSize", value: "25"), .init(name: "search", value: String(search.trimmed.prefix(200)))])
            try Task.checkCancellation(); guard version == generation else { return }
            assets = reset ? response.data : assets + response.data.filter { incoming in !assets.contains { $0.id == incoming.id } }
            page = response.pagination.page; pages = response.pagination.totalPages; total = response.pagination.total; loaded = true
        } catch { if version == generation && !Task.isCancelled { self.error = error.localizedDescription } }
        if version == generation { loading = false }
    }
}
struct AssetFilterView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @Binding var value: AssetFilters
    @State private var draft = AssetFilters()
    @State private var types: [AssetType] = []
    @State private var categories: [String] = []
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Status") { ForEach(assetStatuses, id: \.self) { status in Toggle(displayName(status), isOn: Binding(get: { draft.statuses.contains(status) }, set: { enabled in if enabled { draft.statuses.insert(status) } else { draft.statuses.remove(status) } })) } }
                Section("Narrow your list") {
                    Picker("Type", selection: $draft.type) { Text("All types").tag(""); ForEach(types) { Text($0.name).tag($0.key) } }
                    Picker("Category", selection: $draft.category) { Text("All categories").tag(""); ForEach(categories, id: \.self) { Text($0).tag($0) } }
                    Picker("Sort by", selection: $draft.sort) { Text("Equipment ID").tag("equipmentId"); Text("Name").tag("name"); Text("Status").tag("status"); Text("Location").tag("location") }
                }
                if let error { ErrorNotice(message: error) { Task { await load() } } }
                Button("Reset filters") { draft = AssetFilters() }
            }.navigationTitle("Filters").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Apply") { value = draft; dismiss() }.fontWeight(.semibold) } }
                .task { draft = value; await load() }
        }
    }
    private func load() async { do { types = try await session.api.request("api/asset-types"); categories = try await session.api.request("api/asset-categories"); error = nil } catch { self.error = error.localizedDescription } }
}
