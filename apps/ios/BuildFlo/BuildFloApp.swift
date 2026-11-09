import SwiftUI

@main struct BuildFloApp: App {
    @StateObject private var session = SessionStore()
    var body: some Scene {
        WindowGroup {
            Group { if session.user != nil { AssetBrowser().id(session.user?.id) } else { SignInView() } }
                .environmentObject(session).tint(.blue)
        }
    }
}
