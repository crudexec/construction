import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import QuickLook

private struct PendingUpload: Identifiable { let id = UUID(); let data: Data; let name: String; let mime: String; let category: String }
struct AssetAttachmentsView: View {
    enum Owner {
        case asset(String), order(String), issue(String)
        var path: String {
            switch self { case .asset(let id): return "api/assets/\(id)"; case .issue(let id): return "api/assets/issues/\(id)"; case .order(let id): return "api/work-orders/\(id)" }
        }
    }
    let owner: Owner
    init(asset: Asset) { owner = .asset(asset.id) }
    init(owner: Owner) { self.owner = owner }
    @EnvironmentObject private var session: SessionStore
    @State private var attachments: [Attachment] = []
    @State private var photos: [PhotosPickerItem] = []
    @State private var filePicker = false
    @State private var busy = false
    @State private var loaded = false
    @State private var error: String?
    @State private var progress: String?
    @State private var preview: URL?
    @State private var temporaryFiles: [URL] = []
    @State private var failures: [PendingUpload] = []
    @State private var deleting: Attachment?
    var body: some View {
        List {
            if let progress { Label(progress, systemImage: "arrow.up.doc").font(.subheadline).accessibilityAddTraits(.updatesFrequently) }
            if let error { ErrorNotice(message: error) }
            if !failures.isEmpty { Button("Retry \(failures.count) failed uploads") { let items = failures; failures = []; Task { await upload(items) } }.disabled(busy) }
            if !loaded { ProgressView("Loading attachments…") }
            if loaded && attachments.isEmpty { ContentUnavailableView("Keep everything together", systemImage: "paperclip", description: Text("Add photos, manuals or documents for this asset. Up to 10 MB per file.")) }
            ForEach(["PHOTO", "DOCUMENT"], id: \.self) { category in
                let items = attachments.filter { ($0.category ?? ($0.mimeType.hasPrefix("image/") ? "PHOTO" : "DOCUMENT")) == category }
                if !items.isEmpty { Section(category == "PHOTO" ? "Photos" : "Documents") {
                    ForEach(items) { item in
                        Button { Task { await open(item) } } label: {
                            HStack(spacing: 12) { Image(systemName: category == "PHOTO" ? "photo" : "doc.text").font(.title2).foregroundStyle(.tint); VStack(alignment: .leading, spacing: 5) { Text(item.fileName).foregroundStyle(.primary).lineLimit(2); Text("\(ByteCountFormatter.string(fromByteCount: Int64(item.fileSize), countStyle: .file)) · \(dateLabel(item.createdAt))").font(.caption).foregroundStyle(.secondary) } }
                        }.disabled(busy).swipeActions { if item.source == nil { Button("Delete", role: .destructive) { deleting = item }.disabled(busy) } }
                        if let source = item.source { NavigationLink { if source.kind == "order" { OrderDetail(id: source.id) } else { RepairDetail(id: source.id) } } label: { Text(source.title).font(.caption) } }
                    }
                } }
            }
            if loaded { Text("Choose photos or files using Add. On iPad, you can also drop files here.").font(.footnote).foregroundStyle(.secondary) }
        }.navigationTitle("Photos & documents").navigationBarTitleDisplayMode(.inline)
            .toolbar { Menu { PhotosPicker(selection: $photos, maxSelectionCount: 10, matching: .images) { Label("Photo library", systemImage: "photo.on.rectangle") }; Button { filePicker = true } label: { Label("Choose files", systemImage: "folder") } } label: { Label("Add attachment", systemImage: "plus") }.disabled(busy) }
            .task { await load() }.refreshable { await load() }
            .fileImporter(isPresented: $filePicker, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in switch result { case .success(let urls): Task { await importFiles(urls) }; case .failure(let failure): error = failure.localizedDescription } }
            .onChange(of: photos) { _, items in guard !items.isEmpty else { return }; Task { busy = true; var uploads: [PendingUpload] = []; var messages: [String] = []
                for item in items { do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.85) else { throw APIError(message: "Couldn't read this photo. Try another image.") }
                    guard jpeg.count <= 10 * 1024 * 1024 else { throw APIError(message: "A selected photo exceeds 10 MB.") }
                    uploads.append(PendingUpload(data: jpeg, name: "Photo-\(UUID().uuidString.prefix(8)).jpg", mime: "image/jpeg", category: "PHOTO"))
                } catch { messages.append(error.localizedDescription) } }
                photos = []; await upload(uploads, preparationErrors: messages)
            } }
            .dropDestination(for: URL.self) { urls, _ in guard !busy, urls.allSatisfy(\.isFileURL) else { return false }; Task { await importFiles(urls) }; return true }
            .quickLookPreview($preview)
            .confirmationDialog("Delete this attachment?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("Delete", role: .destructive) { guard let item = deleting else { return }; deleting = nil; Task { busy = true; do { let _: MessageResponse = try await session.api.request(owner.path + "/attachments", method: "DELETE", query: [.init(name: "attachmentId", value: item.id)]); await load(); session.revision += 1 } catch { self.error = error.localizedDescription }; busy = false } }
            }
            .onDisappear { for url in temporaryFiles { try? FileManager.default.removeItem(at: url) }; temporaryFiles = [] }
    }
    private func load() async { do { switch owner {
        case .asset: attachments = try await session.api.request(owner.path + "/attachments")
        default:
            struct Files: Decodable { let attachments: [Attachment] }
            let result: Files = try await session.api.request(owner.path); attachments = result.attachments
        }; error = nil } catch { self.error = error.localizedDescription }; loaded = true }
    private func importFiles(_ urls: [URL]) async {
        guard !busy else { return }
        guard urls.count <= 10 else { error = "Choose up to 10 files at a time."; return }
        busy = true
        var uploads: [PendingUpload] = [], messages: [String] = []
        for url in urls { let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
            do { let metadata = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]); guard metadata.isRegularFile == true else { throw APIError(message: "Choose files, not folders.") }; guard (metadata.fileSize ?? 0) <= 10 * 1024 * 1024 else { throw APIError(message: "\(url.lastPathComponent) exceeds 10 MB.") }
                let data = try Data(contentsOf: url); let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
                uploads.append(PendingUpload(data: data, name: url.lastPathComponent, mime: mime, category: ["image/jpeg", "image/png", "image/gif", "image/webp"].contains(mime) ? "PHOTO" : "DOCUMENT"))
            } catch { messages.append(error.localizedDescription) }
        }
        await upload(uploads, preparationErrors: messages)
    }
    private func upload(_ items: [PendingUpload], preparationErrors: [String] = []) async {
        busy = true; error = nil; var messages = preparationErrors
        for (index, item) in items.enumerated() { progress = "Uploading \(index + 1) of \(items.count): \(item.name)"
            do { try await session.api.upload(path: owner.path + "/attachments", data: item.data, name: item.name, mime: item.mime, category: item.category) } catch { failures.append(item); messages.append("\(item.name): \(error.localizedDescription)") }
        }
        await load(); if !messages.isEmpty { error = messages.joined(separator: "\n") }; progress = nil; busy = false; session.revision += 1
    }
    private func open(_ item: Attachment) async {
        busy = true
        do { let url = try session.api.attachmentURL(item); let data = try await session.api.send(URLRequest(url: url)); let folder = FileManager.default.temporaryDirectory.appendingPathComponent("BuildFlo", isDirectory: true); try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent(UUID().uuidString + "-" + URL(fileURLWithPath: item.fileName).lastPathComponent); try data.write(to: file, options: .completeFileProtection); temporaryFiles.append(file); preview = file
        } catch { self.error = error.localizedDescription }; busy = false
    }
}
