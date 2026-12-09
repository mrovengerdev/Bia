import Foundation
import Security
import os

/// Thin wrapper over a generic-password Keychain item, keyed by `service` + account.
///
/// When the process has no Keychain entitlement (`errSecMissingEntitlement`,
/// `-34018` — unit tests hosted without the app's entitlements), reads and
/// writes land in process memory instead so a session still survives
/// sign-out → test sign-in in the same run. Relaunch still starts empty.
nonisolated struct KeychainStore: Sendable {
    static let shared = KeychainStore(service: "bio.bia.app")

    private let service: String
    private let logger = Logger(subsystem: "bio.bia.app", category: "Keychain")

    init(service: String) {
        self.service = service
    }

    func data(forKey key: String) -> Data? {
        var query = baseQuery(forKey: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecSuccess {
            return item as? Data
        }
        if status != errSecItemNotFound && status != errSecMissingEntitlement {
            logger.error("Keychain read failed for \(key, privacy: .public): \(status)")
        }
        return MemoryFallback.shared.data(service: service, account: key)
    }

    func set(_ data: Data, forKey key: String) {
        // SecItemAdd fails with errSecDuplicateItem on an existing account, so delete first:
        // that turns this into an upsert without a separate read/update branch.
        SecItemDelete(baseQuery(forKey: key) as CFDictionary)

        var attributes = baseQuery(forKey: key)
        attributes[kSecValueData as String] = data
        // The session only needs to be readable once the device has been unlocked at least
        // once since boot; nothing here runs before first unlock.
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecSuccess {
            MemoryFallback.shared.remove(service: service, account: key)
            return
        }
        MemoryFallback.shared.set(data, service: service, account: key)
        if status != errSecMissingEntitlement {
            // A failed write degrades to "signed out on next launch"; trapping would turn a
            // recoverable storage problem into a crash.
            logger.error("Keychain write failed for \(key, privacy: .public): \(status)")
        }
    }

    func removeValue(forKey key: String) {
        let status = SecItemDelete(baseQuery(forKey: key) as CFDictionary)
        MemoryFallback.shared.remove(service: service, account: key)
        if status != errSecSuccess && status != errSecItemNotFound && status != errSecMissingEntitlement {
            logger.error("Keychain delete failed for \(key, privacy: .public): \(status)")
        }
    }

    func string(forKey key: String) -> String? {
        data(forKey: key).flatMap { String(data: $0, encoding: .utf8) }
    }

    func setString(_ value: String, forKey key: String) {
        set(Data(value.utf8), forKey: key)
    }

    private func baseQuery(forKey key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }
}

/// Process-only store used when SecItem is entitlement-blocked.
nonisolated private final class MemoryFallback: @unchecked Sendable {
    static let shared = MemoryFallback()

    private let lock = NSLock()
    private var items: [String: Data] = [:]

    func data(service: String, account: String) -> Data? {
        lock.withLock { items[Self.key(service, account)] }
    }

    func set(_ data: Data, service: String, account: String) {
        lock.withLock { items[Self.key(service, account)] = data }
    }

    func remove(service: String, account: String) {
        lock.withLock { _ = items.removeValue(forKey: Self.key(service, account)) }
    }

    private static func key(_ service: String, _ account: String) -> String {
        "\(service)\u{1e}\(account)"
    }
}
