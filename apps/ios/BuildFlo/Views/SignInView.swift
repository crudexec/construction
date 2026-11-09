import SwiftUI

struct SignInView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var busy = false
    @FocusState private var focus: Field?
    enum Field { case email, password }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "building.2.crop.circle.fill").font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
                        Text("BuildFlo").font(.largeTitle.bold())
                        Text("Your equipment.\nReady for the next job.").font(.title2.weight(.semibold))
                        Text("Sign in to find assets, report issues and keep your team moving.").foregroundStyle(.secondary)
                    }.padding(.vertical, 20)
                }.listRowBackground(Color.clear)
                Section("Company account") {
                    TextField("Email", text: $email).keyboardType(.emailAddress).textContentType(.username).textInputAutocapitalization(.never).autocorrectionDisabled().focused($focus, equals: .email).submitLabel(.next).onSubmit { focus = .password }.accessibilityIdentifier("login.email")
                    SecureField("Password", text: $password).textContentType(.password).focused($focus, equals: .password).submitLabel(.go).onSubmit { login() }.accessibilityIdentifier("login.password")
                }.disabled(busy)
                if let message = error ?? session.notice { Section { ErrorNotice(message: message) } }
                Section {
                    Button(action: login) { HStack { Spacer(); if busy { ProgressView() }; Text(busy ? "Signing in…" : "Sign in").fontWeight(.semibold); Spacer() }.frame(minHeight: 44) }.disabled(busy || email.trimmed.isEmpty || password.isEmpty).accessibilityIdentifier("login.submit")
                } footer: { Text("Use the account from your company invitation. Contact your administrator if you need access.") }
                #if DEBUG
                Section { Button("Explore demo assets") { session.startDemo() }.accessibilityIdentifier("login.demo") } footer: { Text("Sample data only. Changes in demo mode are never sent to a company.") }
                #endif
            }.frame(maxWidth: 650).frame(maxWidth: .infinity).background(Color(uiColor: .systemGroupedBackground))
        }
    }
    private func login() {
        guard !busy, !email.trimmed.isEmpty, !password.isEmpty else { return }
        busy = true; error = nil; focus = nil
        Task { do { try await session.signIn(email: email, password: password); password = "" } catch { self.error = error.localizedDescription }; busy = false }
    }
}
struct AccountView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            Form {
                if let user = session.user {
                    Section("Signed in") { DetailLine(title: "Name", value: "\(user.firstName) \(user.lastName)"); DetailLine(title: "Email", value: user.email); DetailLine(title: "Company", value: user.company.name); DetailLine(title: "Role", value: displayName(user.role)) }
                }
                if session.isDemo { Section { Label("Demo mode · sample data", systemImage: "testtube.2") } }
                Section { Button(session.isDemo ? "Leave demo" : "Sign out", role: .destructive) { confirm = true } }
            }.navigationTitle("Account").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .confirmationDialog("Sign out of BuildFlo?", isPresented: $confirm, titleVisibility: .visible) { Button("Sign out", role: .destructive) { dismiss(); session.signOut() } }
        }
    }
}
