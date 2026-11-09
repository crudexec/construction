import SwiftUI

struct AssetEditor: View {
    let asset: Asset?
    var saved: (String) -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var equipmentId = ""
    @State private var type = "EQUIPMENT"
    @State private var category = ""
    @State private var status = "AVAILABLE"
    @State private var make = ""
    @State private var model = ""
    @State private var serial = ""
    @State private var location = ""
    @State private var notes = ""
    @State private var types: [AssetType] = []
    @State private var definitions: [StatusDefinition] = []
    @State private var error: String?
    @State private var busy = false
    @State private var ready = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Identity") {
                    TextField("Asset name (required)", text: $name).accessibilityIdentifier("editor.name")
                    TextField("Equipment ID", text: $equipmentId).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    Picker("Type", selection: $type) {
                        if !types.contains(where: { $0.key == type }) { Text(displayName(type)).tag(type) }
                        ForEach(types.filter { $0.isActive != false || $0.key == type }) { Text($0.name).tag($0.key) }
                    }
                    TextField("Category", text: $category)
                    Picker("Status", selection: $status) { ForEach(assetStatuses, id: \.self) { Text(displayName($0)).tag($0) }; ForEach(definitions.filter { $0.isActive != false || $0.id == asset?.statusDefinitionId }, id: \.id) { Text($0.name).tag("custom:" + $0.id) } }
                }
                Section("Equipment") { TextField("Make", text: $make); TextField("Model", text: $model); TextField("Serial number", text: $serial).autocorrectionDisabled(); TextField("Location", text: $location) }
                Section("Notes") { TextField("Additional details", text: $notes, axis: .vertical).lineLimit(3...8) }
                if let error { Section { ErrorNotice(message: error, retry: ready ? nil : { Task { await options() } }) } }
            }.disabled(busy).navigationTitle(asset == nil ? "New asset" : "Edit asset").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.disabled(busy || !ready || name.trimmed.isEmpty).fontWeight(.semibold).accessibilityIdentifier("editor.save") }
                }.interactiveDismissDisabled(busy)
                .task {
                    if let asset { name = asset.name; equipmentId = asset.equipmentId ?? ""; type = asset.type; category = asset.category ?? ""; status = asset.statusDefinitionId.map { "custom:" + $0 } ?? asset.status; make = asset.make ?? ""; model = asset.model ?? ""; serial = asset.serialNumber ?? ""; location = asset.currentLocation ?? ""; notes = asset.notes ?? "" }
                    await options()
                }
        }
    }
    private func options() async { do { types = try await session.api.request("api/asset-types"); if asset == nil && !types.contains(where: { $0.key == type && $0.isActive != false }) { type = types.first { $0.isActive != false }?.key ?? "" }; definitions = try await session.api.request("api/asset-statuses", query: [.init(name: "includeInactive", value: "true")]); guard !type.isEmpty else { throw APIError(message: "No active asset types are available. Ask your administrator to add one in settings.") }; error = nil; ready = true } catch { self.error = error.localizedDescription } }
    private func save() async {
        busy = true; error = nil
        let custom = definitions.first { "custom:" + $0.id == status }
        let body: [String: Any] = ["name": name.trimmed, "equipmentId": equipmentId.trimmed, "type": type, "category": category.trimmed, "status": custom?.baseStatus ?? status, "statusDefinitionId": custom?.id as Any? ?? NSNull(), "make": make.trimmed, "model": model.trimmed, "serialNumber": serial.trimmed, "currentLocation": location.trimmed, "notes": notes.trimmed]
        do { let result: Asset = try await session.api.request(asset.map { "api/assets/\($0.id)" } ?? "api/assets", method: asset == nil ? "POST" : "PATCH", body: body); saved(result.id); dismiss() } catch { self.error = error.localizedDescription }
        busy = false
    }
}
