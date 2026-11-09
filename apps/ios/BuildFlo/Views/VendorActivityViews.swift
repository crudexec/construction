import SwiftUI

struct VendorContactsView: View {
    let vendorId: String
    @EnvironmentObject private var session: SessionStore
    @State private var contacts: [VendorContact] = []
    @State private var error: String?
    @State private var loading = true
    @State private var editing: VendorContact?
    @State private var removing: VendorContact?
    @State private var showCreate = false
    @State private var deleting = false
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if loading { ProgressView("Loading contacts…") }
            if contacts.isEmpty && !loading && error == nil { ContentUnavailableView("No contacts yet", systemImage: "person.2", description: Text("Add the people you work with at this vendor.")) }
            ForEach(contacts) { contact in
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(contact.fullName).font(.headline)
                        if let position = contact.position, !position.isEmpty { Text(position).font(.subheadline).foregroundStyle(.secondary) }
                        if contact.isPrimary == true { Label("Primary contact", systemImage: "star").font(.caption) }
                        if contact.isBilling == true { Label("Billing contact", systemImage: "doc.text").font(.caption) }
                    }
                    ContactLink(value: contact.phone, kind: .phone); ContactLink(value: contact.email, kind: .email)
                    if let notes = contact.notes, !notes.isEmpty { Text(notes) }
                    Button("Edit contact") { editing = contact }.disabled(contact.id == nil || deleting)
                    Button("Remove contact", role: .destructive) { removing = contact }.disabled(contact.id == nil || deleting)
                }
            }
        }.navigationTitle("Contacts").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add contact") } }
            .task(id: session.revision) { await load() }.refreshable { await load() }
            .sheet(isPresented: $showCreate) { VendorContactEditor(vendorId: vendorId, contact: nil) { session.revision += 1 } }
            .sheet(item: $editing) { contact in VendorContactEditor(vendorId: vendorId, contact: contact) { session.revision += 1 } }
            .confirmationDialog("Remove \(removing?.fullName ?? "contact")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) { Button("Remove contact", role: .destructive) { if let id = removing?.id { Task { await remove(id) } } } }
    }
    private func load() async {
        loading = true
        do { let result: [VendorContact] = try await session.api.request("api/vendors/\(vendorId)/contacts"); try Task.checkCancellation(); contacts = result; error = nil }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
    private func remove(_ id: String) async {
        deleting = true
        do { let _: MessageResponse = try await session.api.request("api/vendors/\(vendorId)/contacts/\(id)", method: "DELETE"); session.revision += 1 }
        catch { self.error = error.localizedDescription }
        deleting = false; removing = nil
    }
}

struct VendorCommentsView: View {
    let vendorId: String
    @EnvironmentObject private var session: SessionStore
    @State private var comments: [VendorComment] = []
    @State private var loading = true
    @State private var error: String?
    @State private var compose = false
    @State private var reply: VendorComment?
    var body: some View {
        List {
            if let error { ErrorNotice(message: error) { Task { await load() } } }
            if loading { ProgressView("Loading comments…") }
            if comments.isEmpty && !loading && error == nil { ContentUnavailableView("Start a conversation", systemImage: "bubble.left.and.bubble.right", description: Text("Keep vendor updates and context together for your team.")) }
            ForEach(comments) { comment in
                Section {
                    VendorCommentRow(comment: comment)
                    ForEach(comment.replies ?? []) { response in VendorCommentRow(comment: response).padding(.leading, 12) }
                    Button("Reply") { reply = comment }
                }
            }
        }.navigationTitle("Comments").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { compose = true } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("Add comment") } }
            .task { await load() }.refreshable { await load() }
            .sheet(isPresented: $compose) { VendorCommentComposer(vendorId: vendorId, parent: nil) { Task { await load() } } }
            .sheet(item: $reply) { parent in VendorCommentComposer(vendorId: vendorId, parent: parent) { Task { await load() } } }
    }
    private func load() async {
        loading = true
        do { let result: [VendorComment] = try await session.api.request("api/vendors/\(vendorId)/comments"); try Task.checkCancellation(); comments = result; error = nil }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
}
private struct VendorCommentRow: View {
    let comment: VendorComment
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(comment.author?.fullName ?? "Team member").font(.headline)
            Text(comment.content).textSelection(.enabled)
            Text(dateLabel(comment.createdAt)).font(.caption).foregroundStyle(.secondary)
            if comment.isPrivate == true { Label("Admins only", systemImage: "lock").font(.caption) }
            if comment.isPinned == true { Label("Pinned", systemImage: "pin").font(.caption) }
        }.padding(.vertical, 6)
    }
}
private struct VendorCommentComposer: View {
    let vendorId: String
    let parent: VendorComment?
    let saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var composing: Bool
    @State private var content = ""
    @State private var isPrivate = false
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                if let parent { Section("Replying to") { Text(parent.content).lineLimit(4).foregroundStyle(.secondary) } }
                Section("Message") { TextEditor(text: $content).frame(minHeight: 140).focused($composing).accessibilityLabel("Message").accessibilityIdentifier("vendorComment.content") }
                if session.user?.role == "ADMIN" { Section { Toggle("Visible to admins only", isOn: $isPrivate) } }
                if let error { ErrorNotice(message: error) }
            }.disabled(busy).navigationTitle(parent == nil ? "New comment" : "Reply").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(busy) }
                    ToolbarItem(placement: .confirmationAction) { Button(busy ? "Posting…" : "Post") { Task { await post() } }.disabled(busy || content.trimmed.isEmpty).accessibilityIdentifier("vendorComment.post") }
                }.interactiveDismissDisabled(busy).onAppear { isPrivate = parent?.isPrivate ?? false; composing = true }
        }
    }
    private func post() async {
        busy = true; error = nil
        do {
            var body: [String: Any] = ["content": content.trimmed, "isPrivate": isPrivate]
            if let parent { body["parentId"] = parent.id }
            let _: VendorComment = try await session.api.request("api/vendors/\(vendorId)/comments", method: "POST", body: body)
            saved(); dismiss()
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}
