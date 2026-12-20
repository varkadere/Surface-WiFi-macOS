import Foundation
import Security
import Darwin

struct SavedNetwork: Codable {
    let name: String
    let password: String?
}

struct SlotError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct ConnectionSlot {
    let number: Int
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "local.surface.marvell.wifimenu.slots",
         kSecAttrAccount as String: String(number)]
    }

    private func check(_ status: OSStatus) throws {
        if status != errSecSuccess {
            throw SlotError(message: SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)")
        }
    }

    func title() -> String {
        var request = query
        request[kSecReturnAttributes as String] = true
        request[kSecUseAuthenticationUI as String] = kSecUseAuthenticationUIFail
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        if status == errSecItemNotFound { return "Empty" }
        return (item as? [String: Any])?[kSecAttrLabel as String] as? String ?? "Saved connection"
    }

    func read() throws -> SavedNetwork? {
        var request = query
        request[kSecReturnData as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = item as? Data else { throw SlotError(message: "Could not read the saved connection.") }
        return try JSONDecoder().decode(SavedNetwork.self, from: data)
    }

    func forget() throws { try check(SecItemDelete(query as CFDictionary)) }

    func save(_ network: SavedNetwork) throws {
        let attrs: [String: Any] = [kSecAttrLabel as String: network.name, kSecValueData as String: try JSONEncoder().encode(network)]
        let updated = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if updated == errSecItemNotFound {
            try check(SecItemAdd(query.merging(attrs) { _, value in value } as CFDictionary, nil))
        } else { try check(updated) }
    }
}
