import Foundation
import Security

/// Helper for securely storing authentication tokens in the iOS Keychain.
/// On watchOS, falls back to UserDefaults (Keychain access is limited).
enum KeychainHelper {

    enum Key: String {
        case accessToken = "com.blueyourself.accessToken"
        case refreshToken = "com.blueyourself.refreshToken"
        case userDID = "com.blueyourself.userDID"
        case userHandle = "com.blueyourself.userHandle"
        case dpopPrivateKey = "com.blueyourself.dpopPrivateKey"
    }

    // MARK: - Save

    @discardableResult
    static func save(_ value: String, forKey key: Key) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }
        return save(data, forKey: key)
    }

    @discardableResult
    static func save(_ data: Data, forKey key: Key) -> Bool {
        // Delete existing item first
        delete(key)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecAttrService as String: "com.blueyourself",
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    // MARK: - Load

    static func loadString(forKey key: Key) -> String? {
        guard let data = loadData(forKey: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func loadData(forKey key: Key) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecAttrService as String: "com.blueyourself",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    // MARK: - Delete

    @discardableResult
    static func delete(_ key: Key) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key.rawValue,
            kSecAttrService as String: "com.blueyourself"
        ]

        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    // MARK: - Clear All

    static func clearAll() {
        Key.allCases.forEach { delete($0) }
    }
}

extension KeychainHelper.Key: CaseIterable {}
