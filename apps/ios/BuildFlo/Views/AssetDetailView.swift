import SwiftUI

struct AssetDetailView: View {
    let assetId: String
    var deleted: () -> Void = {}
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var typeName: String?
    @State private var asset: Asset?
    @State private var error: String?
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
                        }.padding(.vertical, 10)
                    }
                    if let error { Section { ErrorNotice(message: error) { Task { await load() } } } }
                    Section("Manage") {
                        NavigationLink { AssetIssuesView(asset: asset) } label: { Label("Issues", systemImage: "exclamationmark.bubble"); Spacer(); Text("\(asset._count?.issues ?? 0) open").foregroundStyle(.secondary) }.accessibilityIdentifier("detail.issues")
                        NavigationLink { AssetRequestsView(asset: asset) } label: { Label("Requests", systemImage: "clock"); Spacer(); Text("\(asset.pendingRequestCount ?? 0) pending").foregroundStyle(.secondary) }.accessibilityIdentifier("detail.requests")
                        NavigationLink { AssetAttachmentsView(asset: asset) } label: { Label("Photos & documents", systemImage: "paperclip"); Spacer(); Text("\(asset.attachments?.count ?? 0)").foregroundStyle(.secondary) }
                        NavigationLink { MeterReadingsView(asset: asset) } label: { Label("Meter readings", systemImage: "gauge.with.dots.needle.50percent") }
                        NavigationLink { ServiceHistoryView(records: asset.maintenanceRecords ?? []) } label: { Label("Service history", systemImage: "wrench.and.screwdriver") }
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
            .sheet(isPresented: $edit) { if let asset { AssetEditor(asset: asset) { _ in session.revision += 1 } } }
            .confirmationDialog("Delete this asset and its associated records? This cannot be undone.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete asset", role: .destructive) { Task { deleting = true; do { let _: MessageResponse = try await session.api.request("api/assets/\(assetId)", method: "DELETE"); deleted(); session.revision += 1 } catch { self.error = error.localizedDescription }; deleting = false } }
            }
    }
    private func load() async { do { let result: Asset = try await session.api.request("api/assets/\(assetId)"); try Task.checkCancellation(); asset = result; error = nil; if let types: [AssetType] = try? await session.api.request("api/asset-types") { typeName = types.first { $0.key == result.type }?.name } } catch { if !Task.isCancelled { self.error = error.localizedDescription } } }
}
struct ServiceHistoryView: View {
    let records: [ServiceRecord]
    var body: some View {
        List {
            if records.isEmpty { ContentUnavailableView("No service records", systemImage: "wrench.and.screwdriver", description: Text("Service entries recorded in BuildFlo will appear here.")) }
            ForEach(records) { record in VStack(alignment: .leading, spacing: 6) { Text(record.description ?? displayName(record.type ?? "Service")).font(.headline); Text(dateLabel(record.performedDate)).font(.caption).foregroundStyle(.secondary); if let notes = record.notes { Text(notes).font(.subheadline) } } }
            if records.count == 20 { Text("Showing the latest 20 service records. The full service history is available in BuildFlo on the web.").font(.caption).foregroundStyle(.secondary) }
        }.navigationTitle("Service history").navigationBarTitleDisplayMode(.inline)
    }
}
