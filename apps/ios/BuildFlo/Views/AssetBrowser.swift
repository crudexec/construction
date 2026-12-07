import SwiftUI
import ImageIO

struct AssetFilters: Equatable {
    var statuses = Set(assetStatuses.filter { $0 != "RETIRED" })
    var type = "", category = "", sort = "equipmentId", direction = "asc"
    var query: [URLQueryItem] { [.init(name: "statuses", value: String(data: try! JSONEncoder().encode(statuses.sorted()), encoding: .utf8)), .init(name: "sortField", value: sort), .init(name: "sortDirection", value: direction)] + (type.isEmpty ? [] : [.init(name: "type", value: type)]) + (category.isEmpty ? [] : [.init(name: "category", value: category)]) }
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
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var chooseAsset = false
    @State private var review = false
    @State private var showFilters = false
    @State private var showAccount = false
    @State private var showCreate = false
    private var queryKey: String { search + filters.query.description + String(session.revision) }
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var compactPath: [String] = {
        #if DEBUG
        return CommandLine.arguments.contains("--demo-detail") ? ["demo-excavator"] : []
        #else
        return []
        #endif
    }()
    private var filterSummary: String {
        var items = [String]()
        if filters.statuses == AssetFilters().statuses {
            items.append("Retired hidden")
        } else if filters.statuses.isEmpty {
            items.append("No statuses")
        } else if filters.statuses != Set(assetStatuses) {
            items.append(contentsOf: assetStatuses.filter(filters.statuses.contains).map(displayName))
        }
        if !filters.type.isEmpty { items.append(displayName(filters.type)) }
        if !filters.category.isEmpty { items.append(filters.category) }
        return items.joined(separator: " · ")
    }

    private var registerHeader: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack { registerCount; Spacer(minLength: 12); reviewButton }
                VStack(alignment: .leading, spacing: 4) { registerCount; reviewButton }
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if !filterSummary.isEmpty {
                    Button { showFilters = true } label: {
                        Label(filterSummary, systemImage: "line.3.horizontal.decrease")
                            .labelStyle(RegisterInlineLabel())
                            .font(.footnote).foregroundStyle(.secondary)
                            .frame(minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Change asset filters")
                }
                if session.isDemo {
                    Spacer(minLength: 0)
                    Text("Demo data").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.top, 8)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .contain)
    }

    private var registerCount: some View {
        Group {
            if loaded { Text("\(total) \(total == 1 ? "asset" : "assets")").font(.title3.bold()) }
        }
    }

    private var reviewButton: some View {
        Button { review = true } label: {
            Label("Review & bulk edit", systemImage: "tablecells")
                .labelStyle(RegisterInlineLabel())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color(red: 0.145, green: 0.388, blue: 0.922), in: RoundedRectangle(cornerRadius: 7))
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review and bulk edit")
    }

    private var browserList: some View {
            List(selection: sizeClass == .compact ? nil : $selected) {
                registerHeader
                if let error { Section { ErrorNotice(message: error) { Task { await load(reset: page == 0) } } } }
                ForEach(assets) { asset in
                    if sizeClass == .compact {
                        Button {
                            compactPath = [asset.id]
                        } label: {
                            HStack { RegisterAssetRow(asset: asset); Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("asset.\(asset.id)")
                    } else {
                        NavigationLink(value: asset.id) { RegisterAssetRow(asset: asset) }.accessibilityIdentifier("asset.\(asset.id)")
                    }
                }
                if loading { HStack { Spacer(); ProgressView("Loading assets…"); Spacer() } }
                if loaded && assets.isEmpty && error == nil && !loading {
                    ContentUnavailableView("No assets found", systemImage: "shippingbox", description: Text("Try another search or change your filters."))
                    Button("Reset search and filters") { search = ""; filters = AssetFilters() }
                }
                if !assets.isEmpty && page < pages { Button("Load more assets") { Task { await load(reset: false) } }.disabled(loading).frame(minHeight: 44).accessibilityIdentifier("assets.more") }
            }.listStyle(.plain).navigationTitle("Assets")
                .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Equipment ID, asset name or plate")
                .navigationSplitViewColumnWidth(min: 310, ideal: 390, max: 480)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button { showAccount = true } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("Account") }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button { showFilters = true } label: { Image(systemName: filters == AssetFilters() ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }.accessibilityLabel("Filters")
                        Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add asset")
                    }
                }
                .refreshable { await load(reset: true) }
    }
    var body: some View {
        Group {
            if sizeClass == .compact {
                NavigationStack(path: $compactPath) {
                    browserList.navigationDestination(for: String.self) { id in
                        AssetDetailView(assetId: id) { compactPath.removeAll(); selected = nil }
                    }
                }.onChange(of: compactPath) { _, path in selected = path.last }
            } else {
                NavigationSplitView(columnVisibility: $columnVisibility) { browserList } detail: {
                    NavigationStack {
                        if let selected { AssetDetailView(assetId: selected, deleted: { self.selected = nil }).id(selected) }
                        else {
                            ContentUnavailableView { Label("Assets", systemImage: "shippingbox") }
                                description: { Text("Select an asset to see its issues, work orders and service history.") }
                                actions: { Button("Choose an asset") { chooseAsset = true } }
                        }
                    }
                }.navigationSplitViewStyle(.balanced)
            }
        }
        .task(id: queryKey) {
            do { try await Task.sleep(for: .milliseconds(300)); try Task.checkCancellation(); await load(reset: true) } catch { }
        }
        .sheet(isPresented: $chooseAsset) { FleetAssetPicker { selected = $0.id } }
        .fullScreenCover(isPresented: $review) { NavigationStack { AssetReview().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { review = false } } } } }
        .sheet(isPresented: $showFilters) { AssetFilterView(value: $filters) }
        .sheet(isPresented: $showAccount) { AccountView() }
        .sheet(isPresented: $showCreate) { AssetEditor(asset: nil) { id in selected = id; if sizeClass == .compact { compactPath = [id] }; session.revision += 1 } }
    }
    private func load(reset: Bool) async {
        if !reset && loading { return }
        if reset { generation += 1; assets = []; page = 0; loaded = false }
        let version = generation; loading = true; error = nil
        do {
            let response: AssetPage = try await session.api.request("api/assets", query: filters.query + [.init(name: "page", value: String(reset ? 1 : page + 1)), .init(name: "pageSize", value: "25"), .init(name: "includePhoto", value: "1"), .init(name: "search", value: String(search.trimmed.prefix(200)))])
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
                    Picker("Sort by", selection: $draft.sort) { Text("Equipment ID").tag("equipmentId"); Text("Name").tag("name"); Text("Status").tag("status"); Text("Location").tag("location"); Text("Latest hours").tag("hours"); Text("Purchase price").tag("cost"); Text("License plate").tag("licensePlate") }
                }
                Picker("Direction", selection: $draft.direction) { Text("Ascending").tag("asc"); Text("Descending").tag("desc") }
                if let error { ErrorNotice(message: error) { Task { await load() } } }
                Button("Reset filters") { draft = AssetFilters() }
            }.navigationTitle("Filters").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Apply") { value = draft; dismiss() }.fontWeight(.semibold) } }
                .task { draft = value; await load() }
        }
    }
    private func load() async { do { types = try await session.api.assetTypes(); categories = try await session.api.request("api/asset-categories"); error = nil } catch { self.error = error.localizedDescription } }
}

private struct RegisterAssetRow: View {
    let asset: Asset

    private var reading: String? {
        if let plate = asset.licensePlate?.trimmed, !plate.isEmpty { return plate }
        return asset.hours.map { "\($0.formatted()) h" }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            RegisterThumbnail(asset: asset)
            VStack(alignment: .leading, spacing: 5) {
                Text(asset.name).font(.headline)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { identifiers }
                    VStack(alignment: .leading, spacing: 3) { identifiers }
                }
                .font(.system(.caption, design: .monospaced).weight(.medium))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { statusAndLocation }
                    VStack(alignment: .leading, spacing: 4) { statusAndLocation }
                }
            }
        }
        .padding(.vertical, 7)
        .labelStyle(RegisterInlineLabel())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var identifiers: some View {
        Text(asset.identifier).foregroundStyle(.secondary)
        if let reading {
            Label(reading, systemImage: asset.licensePlate?.trimmed.isEmpty == false ? "car.side" : "gauge.with.dots.needle.50percent")
        }
    }

    @ViewBuilder private var statusAndLocation: some View {
        StatusLabel(status: asset.status, title: asset.statusTitle)
        Label(asset.location, systemImage: "mappin").font(.caption).foregroundStyle(.secondary)
    }
}

private struct RegisterInlineLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

private struct RegisterThumbnail: View {
    let asset: Asset
    @EnvironmentObject private var session: SessionStore
    @State private var photo: UIImage?

    private var ink: Color {
        switch asset.type {
        case "EQUIPMENT": return Color(red: 0.40, green: 0.27, blue: 0.07)
        case "VEHICLE": return Color(red: 0.13, green: 0.29, blue: 0.51)
        case "TOOL": return Color(red: 0.22, green: 0.36, blue: 0.28)
        default: return Color(red: 0.28, green: 0.32, blue: 0.39)
        }
    }

    var body: some View {
        ZStack {
            Color.white
            ink.opacity(0.16)
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else if asset.type == "EQUIPMENT" {
                EquipmentMark().stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(width: 44, height: 34)
            } else {
                Image(systemName: asset.symbol).font(.system(size: 26, weight: .medium)).foregroundStyle(ink)
            }
        }
        .frame(width: 60, height: 60)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
        .task(id: asset.attachments?.first?.url) {
            photo = nil
            guard !session.isDemo, let attachment = asset.attachments?.first,
                  let url = try? session.api.attachmentURL(attachment),
                  let data = try? await session.api.send(URLRequest(url: url)),
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else { return }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                            kCGImageSourceCreateThumbnailWithTransform: true,
                                            kCGImageSourceThumbnailMaxPixelSize: 180]
            if let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary), !Task.isCancelled {
                photo = UIImage(cgImage: thumbnail)
            }
        }
    }
}

// Side profile used as the equipment-type pictogram.
private struct EquipmentMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRoundedRect(in: CGRect(x: 2, y: 25, width: 24, height: 7), cornerSize: CGSize(width: 3.5, height: 3.5))
        path.move(to: CGPoint(x: 4, y: 24))
        for point in [CGPoint(x: 4, y: 17), CGPoint(x: 11, y: 17), CGPoint(x: 13, y: 10),
                      CGPoint(x: 20, y: 10), CGPoint(x: 22, y: 21), CGPoint(x: 25, y: 21), CGPoint(x: 25, y: 24)] {
            path.addLine(to: point)
        }
        path.move(to: CGPoint(x: 22, y: 17))
        for point in [CGPoint(x: 29, y: 4), CGPoint(x: 33, y: 4), CGPoint(x: 39, y: 22),
                      CGPoint(x: 42, y: 23), CGPoint(x: 40, y: 28), CGPoint(x: 34, y: 28), CGPoint(x: 31, y: 25)] {
            path.addLine(to: point)
        }
        path.move(to: CGPoint(x: 24, y: 20))
        path.addLine(to: CGPoint(x: 31, y: 9))
        path.addLine(to: CGPoint(x: 36, y: 22))
        return path.applying(CGAffineTransform(scaleX: rect.width / 44, y: rect.height / 34))
    }
}
