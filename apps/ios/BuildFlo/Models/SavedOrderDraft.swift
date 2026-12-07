import CryptoKit
import Foundation

struct SavedOrderDraft: Codable {
    let version: String, asset: FleetAsset?, title: String, nodes: [RepairNode], status: String
    let scheduled: Bool, hasEnd: Bool, start: Date, end: Date, assignee: String
    let estimates: [String: String], links: Set<String>

    static func file(in folder: URL, server: URL, user: User, orderID: String) -> URL {
        let scope = [server.absoluteString, user.company.id, user.id, orderID].joined(separator: "|")
        let key = SHA256.hash(data: Data(scope.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent("work-order-" + key + ".json")
    }

    func write(to url: URL) throws {
        try JSONEncoder().encode(self).write(to: url, options: [.atomic, .completeFileProtection])
    }

    static func read(from url: URL) throws -> Self {
        try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}
