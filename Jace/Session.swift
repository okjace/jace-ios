import AuthenticationServices
import CryptoKit
import Foundation
import SwiftUI

/// The linked Jace account: signs in with "Sign in with Jace" (OAuth 2.0 + PKCE,
/// no secret), keeps the access token in the Keychain, and loads the profile.
@MainActor
final class Session: NSObject, ObservableObject {
    struct Profile: Decodable {
        let sub: String
        let username: String
        let name: String?
        let picture: String?
        var displayName: String { name?.isEmpty == false ? name! : username }
    }

    @Published private(set) var profile: Profile?
    @Published private(set) var isWorking = false
    @Published var error: String?

    private let tokenKey = "jace_access_token"
    private var authSession: ASWebAuthenticationSession?
    /// The window the sign-in sheet appears over, saved before it starts (presentationAnchor isn't on the main actor).
    nonisolated(unsafe) private var anchorWindow: UIWindow?

    var isLinked: Bool { profile != nil }

    /// On launch: if a token is saved, load the profile (dropping the token if Jace no longer accepts it).
    func restore() async {
        guard Keychain.read(tokenKey) != nil else { return }
        await loadProfile()
    }

    func link() {
        error = nil
        let verifier = Self.randomURLSafe(32)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded()
        let state = Self.randomURLSafe(16)
        var url = URLComponents(url: Config.baseURL.appendingPathComponent("oauth/authorize"), resolvingAgainstBaseURL: false)!
        url.queryItems = [
            .init(name: "response_type", value: "code"),
            .init(name: "client_id", value: Config.clientID),
            .init(name: "redirect_uri", value: Config.redirectURI),
            .init(name: "scope", value: Config.scope),
            .init(name: "state", value: state),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
        ]

        let session = ASWebAuthenticationSession(url: url.url!, callbackURLScheme: Config.callbackScheme) { [weak self] callback, err in
            Task { @MainActor in
                guard let self else { return }
                if let err = err as? ASWebAuthenticationSessionError, err.code == .canceledLogin { return }
                guard let callback, let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems else {
                    self.error = "Couldn't reach Jace. Check your connection and try again."
                    return
                }
                let value = { (name: String) in items.first { $0.name == name }?.value }
                guard value("state") == state else { self.error = "Sign-in didn't match. Try again."; return }
                if let problem = value("error") {
                    self.error = problem == "access_denied" ? "You didn't allow Jace for iPhone." : "Jace said: \(problem)"
                    return
                }
                guard let code = value("code") else { self.error = "Jace didn't send a sign-in code."; return }
                await self.exchange(code: code, verifier: verifier)
            }
        }
        anchorWindow = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        authSession = session
        session.start()
    }

    func unlink() {
        Keychain.delete(tokenKey)
        profile = nil
    }

    private func exchange(code: String, verifier: String) async {
        isWorking = true
        defer { isWorking = false }
        var request = URLRequest(url: Config.baseURL.appendingPathComponent("api/oauth/token"))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let form = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Config.redirectURI,
            "client_id": Config.clientID,
            "code_verifier": verifier,
        ]
        request.httpBody = form.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) ?? "")" }
            .joined(separator: "&").data(using: .utf8)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            struct Token: Decodable { let access_token: String }
            guard (response as? HTTPURLResponse)?.statusCode == 200, let token = try? JSONDecoder().decode(Token.self, from: data) else {
                error = "Jace didn't accept the sign-in. Try again."
                return
            }
            Keychain.save(token.access_token, for: tokenKey)
            await loadProfile()
        } catch {
            self.error = "Couldn't reach Jace. Check your connection and try again."
        }
    }

    private func loadProfile() async {
        guard let token = Keychain.read(tokenKey) else { return }
        var request = URLRequest(url: Config.baseURL.appendingPathComponent("api/oauth/userinfo"))
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 || status == 403 {
                // Signed out on Jace, disconnected, or banned: link again.
                unlink()
                if status == 403 { error = "This Jace account can't be used right now." }
                return
            }
            profile = try JSONDecoder().decode(Profile.self, from: data)
        } catch {
            // Offline: keep the token and try again next launch.
        }
    }

    private static func randomURLSafe(_ bytes: Int) -> String {
        var data = Data(count: bytes)
        _ = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, bytes, $0.baseAddress!) }
        return data.base64URLEncoded()
    }
}

extension Session: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchorWindow ?? ASPresentationAnchor()
    }
}

extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}

extension CharacterSet {
    /// What may appear unescaped in a form-encoded value.
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()
}
