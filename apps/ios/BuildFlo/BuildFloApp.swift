import SwiftUI

@main struct BuildFloApp: App {
    @StateObject private var session = SessionStore()
    var body: some Scene {
        WindowGroup {
            Group { if session.user != nil { WorkspaceView().id(session.user?.id) } else { SignInView() } }
                .environmentObject(session).tint(.blue)
        }
    }
}

struct WorkspaceView: View {
    @State private var tab = CommandLine.arguments.contains("--demo-projects") ? "projects" : (CommandLine.arguments.contains("--demo-vendors") ? "vendors" : "assets")
    var body: some View {
        TabView(selection: $tab) {
            AssetBrowser().tabItem { Label("Assets", systemImage: "shippingbox") }.tag("assets")
            ProjectBrowser().tabItem { Label("Projects", systemImage: "building.2.crop.circle") }.tag("projects")
            VendorBrowser().tabItem { Label("Vendors", systemImage: "building.2") }.tag("vendors")
        }
    }
}
