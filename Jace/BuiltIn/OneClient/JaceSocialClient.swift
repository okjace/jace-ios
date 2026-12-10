import AuthenticationServices
import Foundation
import SwiftUI

/// Friends for OneClient on iPhone come from Jace Social (the same friends Jace OneClient shows
/// on the computer when Use Jace Social is on). Signing in uses "Sign in with Jace".
@MainActor
final class JaceSocialClient: NSObject, ObservableObject {
    static let shared = JaceSocialClient()
    static let baseURL = URL(string: "https://jace-social.vercel.app")!

    struct Person: Decodable, Identifiable, Equatable {
        struct Activity: Decodable, Equatable {
            let type: String?
            let version: String?
            let loader: String?
            let server: String?
            let world: String?
            let modpack: String?
            let details: String?
            let app: String?
        }

        let uuid: String
        let name: String
        let online: Bool?
        let status: String?
        let activity: Activity?
        let custom_status: String?
        let status_emoji: String?
        let minecraft_name: String?
        let handle: String?
        let avatar_url: String?
        let bio: String?
        let pronouns: String?
        let last_seen: String?
        let unread: Int?
        let is_bot: Bool?

        var id: String { uuid }
        var isOnline: Bool { online ?? false }
        var avatar: URL? { avatar_url.flatMap(URL.init(string:)) }

        /// What they're doing, in a few words.
        var doing: String {
            guard isOnline else {
                if let seen = last_seen.flatMap(Self.parseDate) {
                    return "Last seen " + RelativeDateTimeFormatter().localizedString(for: seen, relativeTo: Date())
                }
                return "Offline"
            }
            if let activity, let type = activity.type {
                switch type {
                case "playing":
                    let game = ["Minecraft", activity.version].compactMap { $0 }.joined(separator: " ")
                    if let server = activity.server, !server.isEmpty { return "Playing \(game) on \(server)" }
                    if let world = activity.world, !world.isEmpty { return "Playing \(game) in \(world)" }
                    if let pack = activity.modpack, !pack.isEmpty { return "Playing \(pack)" }
                    return "Playing \(game)"
                case "hosting": return "Hosting a world" + (activity.version.map { " on \($0)" } ?? "")
                case "launcher": return "In the launcher"
                default: break
                }
            }
            if let custom = custom_status, !custom.isEmpty {
                return [status_emoji, custom].compactMap { $0 }.joined(separator: " ")
            }
            switch status {
            case "idle": return "Away"
            case "dnd": return "Do not disturb"
            default: return "Online"
            }
        }

        var isPlaying: Bool { isOnline && (activity?.type == "playing" || activity?.type == "hosting") }

        var statusColor: Color {
            guard isOnline else { return .gray }
            if isPlaying { return Color(red: 0.3, green: 0.9, blue: 0.5) }
            switch status {
            case "idle": return .yellow
            case "dnd": return .red
            default: return .green
            }
        }

        static func parseDate(_ text: String) -> Date? {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return formatter.date(from: text) ?? ISO8601DateFormatter().date(from: text)
        }
    }

    struct Message: Decodable, Identifiable, Equatable {
        let id: Int
        let sender: String
        let recipient: String
        let body: String?
        let created_at: String
        var sent: Date { Person.parseDate(created_at) ?? Date() }
    }

    struct FriendList: Decodable {
        let friends: [Person]
        let incoming: [Person]
        let outgoing: [Person]
    }

    enum Failure: LocalizedError {
        case signedOut, server(String), offline
        var errorDescription: String? {
            switch self {
            case .signedOut: return "Sign in to Jace Social again."
            case .server(let message): return message
            case .offline: return "Couldn't reach Jace Social. Check your connection."
            }
        }
    }

    @Published private(set) var me: Person?
    @Published private(set) var friends: [Person] = []
    @Published private(set) var incoming: [Person] = []
    @Published private(set) var outgoing: [Person] = []
    @Published private(set) var isSigningIn = false
    @Published private(set) var loaded = false
    @Published var problem: String?

    private let tokenKey = "jace.oneclient.social_token"
    private var authSession: ASWebAuthenticationSession?
    private var authCancelled = false
    nonisolated(unsafe) private var anchorWindow: UIWindow?

    var isSignedIn: Bool { Keychain.read(tokenKey) != nil }
    var onlineFriends: [Person] { friends.filter(\.isOnline) }

    // MARK: Signing in

    /// Opens Jace's sign-in, then waits for Jace Social to finish it.
    func signIn() {
        guard !isSigningIn else { return }
        problem = nil
        isSigningIn = true
        Task {
            defer { isSigningIn = false }
            struct Start: Decodable { let url: String; let state: String; let poll_key: String }
            guard let start: Start = try? await request("api/v1/auth/jace", method: "POST", json: [String: String](), signedIn: false),
                  let url = URL(string: start.url) else {
                problem = Failure.offline.errorDescription
                return
            }

            authCancelled = false
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "company.jace.hub") { [weak self] _, error in
                if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    Task { @MainActor in self?.authCancelled = true }
                }
            }
            anchorWindow = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            session.start()

            // Jace Social shows "you can close this tab" when it's done; we pick the result up here.
            struct Result: Decodable { let pending: Bool?; let token: String? }
            let deadline = Date().addingTimeInterval(300)
            while Date() < deadline {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                let path = "api/v1/auth/jace/poll?state=\(start.state.queryEscaped)&key=\(start.poll_key.queryEscaped)"
                do {
                    let result: Result = try await request(path, signedIn: false)
                    if let token = result.token {
                        Keychain.save(token, for: tokenKey)
                        session.cancel()
                        authSession = nil
                        await refresh()
                        return
                    }
                } catch let failure as Failure {
                    if case .server(let message) = failure {
                        session.cancel()
                        problem = message
                        return
                    }
                } catch {}
                if authCancelled { return }
            }
            session.cancel()
        }
    }

    func signOut() {
        if Keychain.read(tokenKey) != nil {
            Task { try? await call("api/v1/auth/signout", method: "POST", json: [String: String]()) }
        }
        Keychain.delete(tokenKey)
        me = nil
        friends = []
        incoming = []
        outgoing = []
        loaded = false
    }

    // MARK: Friends

    func refresh() async {
        guard isSignedIn else { return }
        do {
            async let list: FriendList = request("api/v1/friends")
            async let profile: Person = request("api/v1/me")
            let (friendList, myself) = try await (list, profile)
            friends = friendList.friends.sorted(by: Self.order)
            incoming = friendList.incoming
            outgoing = friendList.outgoing
            me = myself
            loaded = true
            problem = nil
        } catch Failure.signedOut {
            signOut()
            problem = Failure.signedOut.errorDescription
        } catch {
            problem = error.localizedDescription
        }
    }

    /// Playing first, then online, then everyone else by name.
    private static func order(_ a: Person, _ b: Person) -> Bool {
        func rank(_ p: Person) -> Int { p.isPlaying ? 0 : (p.isOnline ? 1 : 2) }
        if rank(a) != rank(b) { return rank(a) < rank(b) }
        return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
    }

    /// A Minecraft name, @handle or Jace username.
    func addFriend(_ name: String) async throws -> String {
        struct Added: Decodable { let status: String; let friend: Person }
        let added: Added = try await request("api/v1/friends", method: "POST", json: ["name": name])
        await refresh()
        return added.status == "accepted" ? "You're now friends with \(added.friend.name)." : "Friend request sent to \(added.friend.name)."
    }

    func respond(_ person: Person, accept: Bool) async {
        do {
            try await call("api/v1/friends/respond", method: "POST", json: RespondBody(uuid: person.uuid, accept: accept))
        } catch {
            problem = error.localizedDescription
        }
        await refresh()
    }

    func remove(_ person: Person) async {
        do {
            try await call("api/v1/friends?uuid=\(person.uuid.queryEscaped)", method: "DELETE")
        } catch {
            problem = error.localizedDescription
        }
        await refresh()
    }

    // MARK: Messages

    func messages(with person: Person) async throws -> [Message] {
        struct Page: Decodable { let messages: [Message] }
        let page: Page = try await request("api/v1/messages?with=\(person.uuid.queryEscaped)")
        return page.messages
    }

    func send(_ text: String, to person: Person) async throws -> Message {
        struct Sent: Decodable { let message: Message }
        let sent: Sent = try await request("api/v1/messages", method: "POST", json: SendBody(to: person.uuid, body: text))
        return sent.message
    }

    // MARK: HTTP

    private struct Empty: Decodable {}
    private struct RespondBody: Encodable { let uuid: String; let accept: Bool }
    private struct SendBody: Encodable { let to: String; let body: String }

    private func call(_ path: String, method: String, json: (any Encodable)? = nil) async throws {
        let _: Empty = try await request(path, method: method, json: json)
    }

    private func request<T: Decodable>(_ path: String, method: String = "GET", json: (any Encodable)? = nil,
                                       signedIn: Bool = true) async throws -> T {
        guard let url = URL(string: path, relativeTo: Self.baseURL) else { throw Failure.offline }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        if signedIn {
            guard let token = Keychain.read(tokenKey) else { throw Failure.signedOut }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let json {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(json)
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.offline
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 && signedIn { throw Failure.signedOut }
        guard (200..<300).contains(status) else {
            struct Problem: Decodable { let error: String }
            throw Failure.server((try? JSONDecoder().decode(Problem.self, from: data))?.error ?? "Jace Social had a problem. Try again.")
        }
        if T.self == Empty.self { return Empty() as! T }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw Failure.server("Jace Social sent an unexpected answer.")
        }
    }
}

extension JaceSocialClient: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchorWindow ?? ASPresentationAnchor()
    }
}

private extension String {
    var queryEscaped: String { addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) ?? self }
}
