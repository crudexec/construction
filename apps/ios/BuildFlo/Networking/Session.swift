import SwiftUI
import Security

struct KeychainStore {
    let account: String
    private var query: [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.buildflo.session", kSecAttrAccount as String: account] }
    func read() -> Data? {
        var q = query; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?; guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess else { return nil }; return result as? Data
    }
    func save(_ data: Data) throws {
        let attrs: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(query.merging(attrs) { _, new in new } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw APIError(message: "Couldn't securely save your session. Please try signing in again.") }
    }
    func clear() { SecItemDelete(query as CFDictionary) }
}
@MainActor final class SessionStore: ObservableObject {
    @Published var user: User?
    @Published var isDemo = false
    @Published var notice: String?
    @Published var revision = 0
    let api: APIClient
    let keychain: KeychainStore
    init() {
        var url = URL(string: "https://buildflowapp.com")!
        #if DEBUG
        if let index = CommandLine.arguments.firstIndex(of: "--api-url"), CommandLine.arguments.count > index + 1,
           let custom = URL(string: CommandLine.arguments[index + 1]), custom.scheme == "https" || (custom.scheme == "http" && ["127.0.0.1", "localhost"].contains(custom.host ?? "")) { url = custom }
        #endif
        api = APIClient(baseURL: url); keychain = KeychainStore(account: url.absoluteString)
        if let data = keychain.read(), let saved = try? JSONDecoder().decode(LoginResponse.self, from: data) { user = saved.user; api.token = saved.token }
        api.expired = { [weak self] in self?.signOut(); self?.notice = "Your session has expired. Please sign in again." }
        #if DEBUG
        if CommandLine.arguments.contains("--demo") { startDemo() }
        #endif
    }
    func signIn(email: String, password: String) async throws {
        let result: LoginResponse = try await api.request("api/auth/login", method: "POST", body: ["email": email.trimmed.lowercased(), "password": password])
        try keychain.save(JSONEncoder().encode(result))
        api.token = result.token; user = result.user; notice = nil; isDemo = false
    }
    func signOut() { keychain.clear(); api.token = nil; user = nil; isDemo = false; revision += 1
        #if DEBUG
        api.demo = nil
        #endif
    }
    #if DEBUG
    func startDemo() { api.token = nil; api.demo = DemoTransport(); user = DemoTransport.user; isDemo = true; notice = nil }
    #endif
}
