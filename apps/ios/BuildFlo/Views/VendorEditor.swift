import SwiftUI

struct VendorEditor: View {
    let vendor: Vendor?
    let saved: (String) -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: VendorDraft
    @State private var categories: [VendorCategory] = []
    @State private var error: String?
    @State private var categoryError: String?
    @State private var busy = false
    init(vendor: Vendor?, saved: @escaping (String) -> Void) { self.vendor = vendor; self.saved = saved; _draft = State(initialValue: VendorDraft(vendor)) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Vendor") {
                    TextField("Company name", text: $draft.companyName).accessibilityIdentifier("vendorEditor.company")
                    TextField("Contact name", text: $draft.name).accessibilityIdentifier("vendorEditor.name")
                    Picker("Type", selection: $draft.type) { ForEach(vendorTypes, id: \.self) { Text(displayName($0)).tag($0) } }
                    Picker("Trade", selection: $draft.categoryId) {
                        Text("No trade selected").tag("")
                        ForEach(categories.filter { $0.isActive != false || $0.id == draft.categoryId }) { Text($0.name).tag($0.id) }
                        if !draft.categoryId.isEmpty && !categories.contains(where: { $0.id == draft.categoryId }) { Text(vendor?.category?.name ?? "Current trade").tag(draft.categoryId) }
                    }
                    if vendor != nil { Toggle("Active", isOn: $draft.isActive) }
                    if let categoryError { ErrorNotice(message: categoryError) { Task { await loadCategories() } } }
                }
                Section("Contact details") {
                    TextField("Email", text: $draft.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Phone", text: $draft.phone).keyboardType(.phonePad)
                    TextField("Website", text: $draft.website).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section("Address") {
                    TextField("Street address", text: $draft.address); TextField("City", text: $draft.city)
                    TextField("State / region", text: $draft.state); TextField("ZIP / postal code", text: $draft.zipCode).textInputAutocapitalization(.characters).autocorrectionDisabled()
                }
                Section("Business information") {
                    TextField("License number", text: $draft.licenseNumber)
                    TextField("Insurance information", text: $draft.insuranceInfo, axis: .vertical)
                    TextField("Payment terms", text: $draft.paymentTerms, axis: .vertical)
                    TextField("Scope of work", text: $draft.scopeOfWork, axis: .vertical).lineLimit(3...8)
                }
                Section("Notes") { TextField("Notes for your team", text: $draft.notes, axis: .vertical).lineLimit(3...8) }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(vendor == nil ? "New vendor" : "Edit vendor").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.fontWeight(.semibold).disabled(busy || draft.name.trimmed.isEmpty || draft.companyName.trimmed.isEmpty).accessibilityIdentifier("vendorEditor.save") }
                }.interactiveDismissDisabled(busy).task { await loadCategories() }
        }
    }
    private func loadCategories() async { do { categories = try await session.api.request("api/vendor-categories", query: [.init(name: "includeInactive", value: "true")]); categoryError = nil } catch { categoryError = "Trades couldn't be loaded. Your existing selection is preserved. \(error.localizedDescription)" } }
    private func save() async {
        busy = true; error = nil
        do {
            let result: Vendor = try await session.api.request(vendor.map { "api/vendors/\($0.id)" } ?? "api/vendors", method: vendor == nil ? "POST" : "PUT", body: draft.body)
            saved(result.id); dismiss()
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}

struct VendorContactEditor: View {
    let vendorId: String
    let contact: VendorContact?
    let saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var firstName: String
    @State private var lastName: String
    @State private var email: String
    @State private var phone: String
    @State private var position: String
    @State private var notes: String
    @State private var primary: Bool
    @State private var billing: Bool
    @State private var busy = false
    @State private var error: String?
    init(vendorId: String, contact: VendorContact?, saved: @escaping () -> Void) {
        self.vendorId = vendorId; self.contact = contact; self.saved = saved
        _firstName = State(initialValue: contact?.firstName ?? ""); _lastName = State(initialValue: contact?.lastName ?? "")
        _email = State(initialValue: contact?.email ?? ""); _phone = State(initialValue: contact?.phone ?? "")
        _position = State(initialValue: contact?.position ?? ""); _notes = State(initialValue: contact?.notes ?? "")
        _primary = State(initialValue: contact?.isPrimary ?? false); _billing = State(initialValue: contact?.isBilling ?? false)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Contact") {
                    TextField("First name", text: $firstName).accessibilityIdentifier("contact.firstName")
                    TextField("Last name", text: $lastName).accessibilityIdentifier("contact.lastName")
                    TextField("Position", text: $position)
                    TextField("Email", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Phone", text: $phone).keyboardType(.phonePad)
                }
                Section { Toggle("Primary contact", isOn: $primary); Toggle("Billing contact", isOn: $billing) }
                Section("Notes") { TextField("Contact notes", text: $notes, axis: .vertical).lineLimit(3...8) }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(contact == nil ? "New contact" : "Edit contact").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Saving…" : "Save") { Task { await save() } }.disabled(busy || firstName.trimmed.isEmpty || lastName.trimmed.isEmpty).accessibilityIdentifier("contact.save") }
                }.interactiveDismissDisabled(busy)
        }
    }
    private func save() async {
        busy = true; error = nil
        do {
            let path = "api/vendors/\(vendorId)/contacts" + (contact?.id.map { "/\($0)" } ?? "")
            let _: VendorContact = try await session.api.request(path, method: contact == nil ? "POST" : "PUT", body: ["firstName": firstName.trimmed, "lastName": lastName.trimmed, "email": email.trimmed, "phone": phone.trimmed, "position": position.trimmed, "notes": notes.trimmed, "isPrimary": primary, "isBilling": billing])
            saved(); dismiss()
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}
