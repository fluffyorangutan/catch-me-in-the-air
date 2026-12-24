import Foundation
import Security

protocol CredentialStore: Sendable {
    func load() throws -> RDCredentials?
    func save(_ credentials: RDCredentials) throws
    func clear() throws
}

enum KeychainError: Error, Equatable {
    case status(OSStatus)
}

/// Keeps the Real-Debrid client id, client secret, access token and refresh token in one
/// generic-password Keychain item. Nothing goes to disk outside the Keychain.
struct KeychainCredentialStore: CredentialStore {
    let service: String
    let account: String

    // The service name and the bundle id keep the old app name (D-09 and D-14 changed the name, not these).
    init(service: String = "local.ipodtouch.realdebrid", account: String = "credentials") {
        self.service = service
        self.account = account
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func load() throws -> RDCredentials? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw KeychainError.status(status) }
        return try JSONDecoder().decode(RDCredentials.self, from: data)
    }

    func save(_ credentials: RDCredentials) throws {
        let data = try JSONEncoder().encode(credentials)
        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw KeychainError.status(status) }
        var add = baseQuery
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(add as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeychainError.status(addStatus) }
    }

    func clear() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError.status(status) }
    }
}
