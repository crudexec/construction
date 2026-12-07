import SwiftUI

struct AssetDetailView: View {
    let assetId: String
    var deleted: () -> Void = {}
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var typeName: String?
    @State private var asset: Asset?
    @State private var loadID = UUID()
    @State private var error: String?
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var activeAction: DetailAction?
    @State private var edit = false
    @State private var deleting = false
    @State private var confirmDelete = false
    var body: some View {
        Group {
            if let asset {
                List {
                    Section {
                        if session.isDemo { Label("Demo asset · sample data", systemImage: "testtube.2").font(.caption).foregroundStyle(.secondary) }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top) { Image(systemName: asset.symbol).font(.largeTitle).foregroundStyle(.tint); Spacer(); StatusLabel(status: asset.status, title: asset.statusTitle) }
                            Text(asset.identifier).font(.subheadline.monospaced().weight(.medium)).foregroundStyle(.secondary).textSelection(.enabled)
                            Text(asset.name).font(.title2.bold()).textSelection(.enabled)
                            Label(asset.location, systemImage: "mappin.and.ellipse").font(.subheadline).foregroundStyle(.secondary)
                            actionButtons(for: asset)
                        }.padding(.vertical, 10)
                    }
                    if let error { Section { ErrorNotice(message: error) { Task { await load() } } } }
                    Section("Manage") {
                        NavigationLink { IssueBoard(asset: asset) } label: { Label("Issues", systemImage: "exclamationmark.bubble"); Spacer(); Text("\(asset._count?.issues ?? 0) open").foregroundStyle(.secondary) }.accessibilityIdentifier("detail.issues")
                        NavigationLink {
                            if let current = Binding(self.$asset) { AssetRequestsView(asset: current, refreshAsset: load) }
                        } label: { Label("Requests", systemImage: "clock"); Spacer(); if let count = asset.pendingRequestCount { Text("\(count) pending").foregroundStyle(.secondary) } }.accessibilityIdentifier("detail.requests")
                        NavigationLink { AssetAttachmentsView(asset: asset) } label: { Label("Photos & documents", systemImage: "paperclip") }
                        NavigationLink { MeterReadingsView(asset: asset) } label: { Label("Meter readings", systemImage: "gauge.with.dots.needle.50percent") }
                        NavigationLink { OrderBoard(asset: FleetAsset(asset)) } label: { Label("Work orders", systemImage: "list.clipboard") }
                        NavigationLink { FleetMaintenance(asset: asset) } label: { Label("Maintenance schedules", systemImage: "calendar") }
                        NavigationLink { FleetHistory(asset: asset, kind: .service) } label: { Label("Service history", systemImage: "wrench.and.screwdriver") }
                        NavigationLink { FleetHistory(asset: asset, kind: .inspection) } label: { Label("Inspections", systemImage: "checklist") }
                    }
                    Section("Asset information") {
                        DetailLine(title: "Type", value: typeName ?? displayName(asset.type)); DetailLine(title: "Category", value: asset.category)
                        DetailLine(title: "Make / model", value: [asset.make, asset.model].compactMap { $0 }.joined(separator: " "))
                        DetailLine(title: "Year", value: asset.year.map(String.init)); DetailLine(title: "Serial number", value: asset.serialNumber)
                        DetailLine(title: "VIN", value: asset.vin); DetailLine(title: "License plate", value: asset.licensePlate)
                        DetailLine(title: "Assigned to", value: asset.currentAssignee?.fullName)
                    }
                    if let description = asset.description, !description.isEmpty { Section("Description") { Text(description).textSelection(.enabled) } }
                    Section("Purchase") { DetailLine(title: "Cost", value: asset.purchaseCost.map { $0.formatted(.currency(code: session.user?.company.currency ?? "USD")) }); DetailLine(title: "Purchased", value: dateLabel(asset.purchaseDate)); DetailLine(title: "Warranty expires", value: dateLabel(asset.warrantyExpiry)) }
                    if let notes = asset.notes, !notes.isEmpty { Section("Notes") { Text(notes).textSelection(.enabled) } }
                    if session.user?.role == "ADMIN" { Section { Button("Delete asset", role: .destructive) { confirmDelete = true }.disabled(deleting) } }
                }.refreshable { await load() }
            } else if let error { ContentUnavailableView { Label("Couldn't load asset", systemImage: "wifi.exclamationmark") } description: { Text(error) } actions: { Button("Try again") { Task { await load() } } } }
            else { ProgressView("Loading asset…") }
        }.navigationTitle("Asset details").navigationBarTitleDisplayMode(.inline)
            .toolbar { if asset != nil { ToolbarItem(placement: .topBarTrailing) { Button("Edit") { edit = true }.disabled(deleting) } } }
            .task(id: session.revision) { await load() }
            .sheet(item: $activeAction) { action in
                if let asset {
                    switch action {
                    case .report: AssetActionForm(asset: asset, kind: .issue, saved: didSave)
                    case .order: OrderEditor(asset: FleetAsset(asset), saved: didSave)
                    case .reading: AssetActionForm(asset: asset, kind: .reading, saved: didSave)
                    case .request: AssetActionForm(asset: asset, kind: .request, saved: didSave)
                    }
                }
            }
            .sheet(isPresented: $edit) { if let asset { AssetEditor(asset: asset) { _ in session.revision += 1 } } }
            .confirmationDialog("Delete this asset and its associated records? This cannot be undone.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete asset", role: .destructive) { Task { deleting = true; do { let _: MessageResponse = try await session.api.request("api/assets/\(assetId)", method: "DELETE"); deleted(); session.revision += 1 } catch { self.error = error.localizedDescription }; deleting = false } }
            }
    }
    private func didSave() { session.revision += 1 }

    private func actionButtons(for asset: Asset) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: textSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(DetailAction.allCases) { action in
                if action != .request || asset.status == "AVAILABLE" {
                    Button { activeAction = action } label: {
                        HStack(spacing: 6) {
                            Image(systemName: action.symbol).accessibilityHidden(true)
                            Text(action.rawValue)
                        }
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, 10)
                        .foregroundStyle(action == .report ? Color.white : Color.primary)
                        .background(action == .report ? Color(red: 0.145, green: 0.388, blue: 0.922) : Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 4)
    }

    private enum DetailAction: String, CaseIterable, Identifiable {
        case report = "Report issue"
        case order = "New work order"
        case reading = "Log reading"
        case request = "Request asset"

        var id: Self { self }
        var symbol: String {
            switch self {
            case .report: return "exclamationmark.bubble"
            case .order: return "list.clipboard"
            case .reading: return "gauge.with.dots.needle.50percent"
            case .request: return "calendar.badge.plus"
            }
        }
    }

    private func load() async {
        let currentLoad = UUID()
        loadID = currentLoad
        do {
            var result: Asset = try await session.api.request("api/assets/\(assetId)")
            guard !Task.isCancelled, loadID == currentLoad else { return }
            asset = result
            error = nil
            if result.pendingRequestCount == nil {
                result.pendingRequestCount = try await session.api.pendingRequestCount(for: result.id)
                guard !Task.isCancelled, loadID == currentLoad else { return }
                asset = result
            }
            if let types = try? await session.api.assetTypes(), !Task.isCancelled, loadID == currentLoad {
                typeName = types.first { $0.key == result.type }?.name
            }
        } catch {
            if !Task.isCancelled, loadID == currentLoad { self.error = error.localizedDescription }
        }
    }
}
