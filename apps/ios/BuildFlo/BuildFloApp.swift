import SwiftUI

@main struct BuildFloApp: App {
    @StateObject private var session = SessionStore()
    var body: some Scene {
        WindowGroup {
            Group {
                if let user = session.user {
                    WorkspaceView(companyName: user.company.name.trimmed).id(user.id)
                } else {
                    SignInView()
                }
            }
            .environmentObject(session).tint(.blue)
        }
    }
}

@MainActor final class OrderWorkspace: ObservableObject {
    @Published var order: RepairOrder?
    @Published var tab = CommandLine.arguments.contains("--demo-projects") ? "projects" : (CommandLine.arguments.contains("--demo-vendors") ? "vendors" : "assets")
    private var origin = "fleet"
    func open(_ order: RepairOrder) {
        origin = tab
        self.order = order
        tab = "order-editor"
    }
    func close() {
        tab = origin
        order = nil
    }
}

struct WorkspaceView: View {
    let companyName: String
    @StateObject private var workspace = OrderWorkspace()
    @EnvironmentObject private var session: SessionStore
    var body: some View {
        VStack(spacing: 0) {
            if !companyName.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "building.2.fill")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    Text(companyName)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Company, " + companyName)
                        .accessibilityIdentifier("workspace.company")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(.bar)
                .overlay(alignment: .bottom) { Divider() }
            }
            TabView(selection: $workspace.tab) {
                AssetBrowser().tabItem { Label("Assets", systemImage: "shippingbox") }.tag("assets")
                NavigationStack {
                    List {
                        NavigationLink { AssetReview() } label: { Label("Asset review", systemImage: "tablecells") }
                        NavigationLink { IssueBoard() } label: { Label("Issues", systemImage: "exclamationmark.bubble") }
                        NavigationLink { AssetRequestsView() } label: { Label("Asset requests", systemImage: "clock") }
                        NavigationLink { OrderBoard() } label: { Label("Work orders", systemImage: "wrench.and.screwdriver") }
                    }.navigationTitle("Fleet")
                }.tabItem { Label("Fleet", systemImage: "wrench.and.screwdriver") }.tag("fleet")
                ProjectBrowser().tabItem { Label("Projects", systemImage: "building.2.crop.circle") }.tag("projects")
                if let order = workspace.order {
                    OrderEditor(order: order, closeTab: workspace.close) { session.revision += 1 }
                        .id(order.id).tabItem { Label("Editor", systemImage: "square.and.pencil") }.tag("order-editor")
                }
                VendorBrowser().tabItem { Label("Vendors", systemImage: "building.2") }.tag("vendors")
            }
        }.environmentObject(workspace)
    }
}
