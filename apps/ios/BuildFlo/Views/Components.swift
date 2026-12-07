import SwiftUI

struct StatusLabel: View {
    let status: String
    var title: String? = nil
    var color: Color {
        switch status { case "AVAILABLE", "APPROVED", "RESOLVED", "RETURNED", "COMPLETED", "ACTIVE": return .green
        case "IN_USE", "IN_PROGRESS": return .blue
        case "UNDER_MAINTENANCE", "PENDING": return .orange
        case "LOST_DAMAGED", "OPEN", "URGENT", "OVERDUE": return .red
        default: return .secondary }
    }
    var body: some View {
        Label {
            Text(title ?? displayName(status)).foregroundStyle(.primary)
        } icon: {
            Image(systemName: status == "AVAILABLE" ? "checkmark.circle.fill" : "circle.fill").foregroundStyle(color)
        }.font(.caption.weight(.medium))
    }
}
struct ErrorNotice: View {
    let message: String
    var retry: (() -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            if let retry { Button("Try again", action: retry).frame(minHeight: 44) }
        }.font(.subheadline).accessibilityElement(children: .contain)
    }
}
struct DetailLine: View {
    let title: String
    let value: String?
    var body: some View { LabeledContent(title) { Text(value?.isEmpty == false ? value! : "—").foregroundStyle(.secondary).multilineTextAlignment(.trailing).textSelection(.enabled) } }
}
struct AssetRow: View {
    let asset: Asset
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: asset.symbol).font(.title2).foregroundStyle(.tint).frame(width: 32).padding(.top, 4).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(asset.identifier).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(asset.name).font(.headline).fixedSize(horizontal: false, vertical: true)
                StatusLabel(status: asset.status, title: asset.statusTitle)
                Label(asset.location, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }.padding(.vertical, 6)
    }
}
