import Foundation
import Security


/// Keeps the session token of each server in the Keychain, so a token only ever goes
/// to the server that created it.
nonisolated struct TokenStore: Sendable {
    let service: String

    func load(for server: URL) -> String? {
        var query = makeQuery(for: server)
        query[kSecReturnData as String] = true
        var item: CFTypeRef?

        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    /// Returns whether the Keychain accepted the token.
    @discardableResult
    func save(_ token: String, for server: URL) -> Bool {
        delete(for: server)
        var query = makeQuery(for: server)
        query[kSecValueData as String] = Data(token.utf8)
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    func delete(for server: URL) {
        SecItemDelete(makeQuery(for: server) as CFDictionary)
    }

    private func makeQuery(for server: URL) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: server.absoluteString,
        ]
    }
}
