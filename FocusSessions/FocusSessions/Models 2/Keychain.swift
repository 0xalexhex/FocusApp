import Foundation
import Security

/// Minimal Keychain wrapper for storing the AI provider API key.
/// The key is a secret, so it lives in the macOS Keychain rather than UserDefaults
/// (which is where everything else in this app is stored — this is the one exception).
enum Keychain {
    /// Account name under which the AI API key is stored.
    static let apiKeyAccount = "ai-provider-api-key"
    private static let service = "com.focussessions.app"

    @discardableResult
    static func set(_ value: String, account: String = apiKeyAccount) -> Bool {
        let data = Data(value.utf8)
        // Delete any existing item first so we always overwrite cleanly.
        delete(account: account)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func get(account: String = apiKeyAccount) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    @discardableResult
    static func delete(account: String = apiKeyAccount) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static var hasAPIKey: Bool {
        hasAPIKey(account: apiKeyAccount)
    }

    static func hasAPIKey(account: String) -> Bool {
        guard let key = get(account: account) else { return false }
        return !key.isEmpty
    }
}
