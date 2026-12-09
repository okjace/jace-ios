import Foundation

/// Where Jace is and how this app signs in to it.
enum Config {
    static let baseURL = URL(string: "https://jace.company")!
    /// The "Jace for iPhone" app registered on Jace (an official app, so sign-in needs no extra screen).
    /// A public client: it signs in with PKCE and has no secret, so this id is safe to ship.
    static let clientID = "bfa9de5a-6713-4c4e-aac2-c495756aa6bb"
    /// Jace sends the sign-in back here (registered as this app's redirect URI and URL scheme).
    static let redirectURI = "company.jace.hub:/oauth"
    static let callbackScheme = "company.jace.hub"
    static let scope = "profile"
}
