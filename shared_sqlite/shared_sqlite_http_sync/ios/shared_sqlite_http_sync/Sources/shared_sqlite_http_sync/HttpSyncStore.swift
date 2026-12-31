import Foundation
import Security

/// Keeps the sync plans, which contain access tokens, in the Keychain of this
/// device. They can be read in the background after the first unlock.
enum HttpSyncStore {
    private static let service = "dev.nesmin.shared_sqlite.http_sync"

    static func names() -> [String] {
        var query = item()
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return [] }
        return (result as? [[String: Any]] ?? []).compactMap { $0[kSecAttrAccount as String] as? String }
    }

    static func read(_ name: String) -> [String: Any]? {
        var query = item(name)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func write(_ name: String, _ plan: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: plan)
        remove(name)
        var query = item(name)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SyncStopped("The Keychain refused the sync settings (\(status)).", retry: false)
        }
    }

    static func remove(_ name: String) {
        SecItemDelete(item(name) as CFDictionary)
    }

    private static func item(_ name: String? = nil) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        if let name { query[kSecAttrAccount as String] = name }
        return query
    }
}
