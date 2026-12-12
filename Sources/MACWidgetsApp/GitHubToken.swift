import Foundation

/// The sign-in for one GitHub account. It is kept in memory and in the Keychain only.
struct GitHubToken: Codable, Equatable, Sendable {
    let access: String
    /// Gives the next token, once. Nil when GitHub issued a token that does not expire.
    let refresh: String?
    let expiresAt: Date?
    let scope: String
}

/// Keeps the token out of logs, alerts and crash reports, even when a value is printed by mistake.
extension GitHubToken: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    var description: String { "GitHubToken(hidden)" }
    var debugDescription: String { description }
    var customMirror: Mirror { Mirror(self, children: [:]) }
}

protocol TokenVault: Sendable {
    /// Nil when nothing is saved. Without `asking`, macOS never shows a window and the read fails instead.
    func read(asking: Bool) throws -> GitHubToken?
    func write(_ token: GitHubToken) throws
    func delete() throws
}

enum VaultError: Error, Equatable {
    /// The item was saved by another build of the app. Only the person can allow reading it.
    case locked
    case failed(OSStatus)
}

/// Keeps the token in the login keychain of this Mac.
///
/// The app is signed without an Apple certificate, so macOS takes every update for a different app. It may
/// see, delete and add the item, but not read what an older build saved.
struct KeychainVault: TokenVault {
    static let service = "MAC Widgets GitHub"

    private var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: Self.service,
         kSecAttrAccount as String: "token"]
    }

    func read(asking: Bool) throws -> GitHubToken? {
        if !asking { prompts.allow(false) }
        defer { if !asking { prompts.allow(true) } }
        var query = item
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &result) {
        case errSecSuccess:
            // Nobody can use an item that does not hold a token, so it counts as missing.
            return (result as? Data).flatMap { try? JSONDecoder().decode(GitHubToken.self, from: $0) }
        case errSecItemNotFound: return nil
        default: throw VaultError.locked
        }
    }

    /// Replaces the item instead of changing it. A changed item would keep the access list of the older build.
    func write(_ token: GitHubToken) throws {
        try delete()
        var new = item
        new[kSecValueData as String] = try JSONEncoder().encode(token)
        new[kSecAttrLabel as String] = Self.service
        let status = SecItemAdd(new as CFDictionary, nil)
        guard status == errSecSuccess else { throw VaultError.failed(status) }
    }

    func delete() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw VaultError.failed(status) }
    }

    private var prompts: any KeychainPrompts { SystemPrompts() }
}

private protocol KeychainPrompts {
    func allow(_ allowed: Bool)
}

/// The call is deprecated without a replacement for the login keychain, which is the only one open to an app
/// without an Apple certificate.
private struct SystemPrompts: KeychainPrompts {
    @available(macOS, deprecated: 10.10)
    func allow(_ allowed: Bool) { SecKeychainSetUserInteractionAllowed(allowed) }
}
