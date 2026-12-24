import Foundation
import Security

/// Where the app leaves the small copy that widgets read. The store itself stays in the app's own container;
/// the copy sits in a keychain group both targets share, so no App Group has to be registered by hand.
enum GlanceStore {
    /// `$(AppIdentifierPrefix)com.ferrily.app.shared` in both targets' entitlements.
    static let group = "46V47ZSX5V.com.ferrily.app.shared"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.ferrily.app.widgets",
         kSecAttrAccount as String: "glance.v1",
         kSecAttrAccessGroup as String: group]
    }

    static func load() -> GlanceData? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(GlanceData.self, from: data)
    }

    /// Returns true when something changed, so widgets reload only when needed.
    @discardableResult
    static func save(_ glance: GlanceData) -> Bool {
        guard load() != glance, let data = try? JSONEncoder().encode(glance) else { return false }
        // Readable after the first unlock, so Lock Screen widgets work; never leaves this device.
        let attributes: [String: Any] = [kSecValueData as String: data,
                                         kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            return SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil) == errSecSuccess
        }
        return status == errSecSuccess
    }
}
