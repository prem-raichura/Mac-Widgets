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
