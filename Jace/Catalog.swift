import Foundation

/// Jace's apps that open on the web, from https://jace.company/api/apps.
struct CatalogApp: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let url: URL
    let iconUrl: URL?

    /// Opening this in Safari offers to add the app's icon to the Home Screen (a Web Clip profile).
    var homeScreenURL: URL {
        var c = URLComponents(url: Config.baseURL.appendingPathComponent("api/ios/webclip"), resolvingAgainstBaseURL: false)!
        c.queryItems = [.init(name: "app", value: id)]
        return c.url!
    }
}

@MainActor
final class Catalog: ObservableObject {
    @Published private(set) var apps: [CatalogApp] = []
    @Published private(set) var isLoading = false
    @Published private(set) var error: String?

    static let allHomeScreenURL: URL = {
        var c = URLComponents(url: Config.baseURL.appendingPathComponent("api/ios/webclip"), resolvingAgainstBaseURL: false)!
        c.queryItems = [.init(name: "app", value: "all")]
        return c.url!
    }()

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: Config.baseURL.appendingPathComponent("api/apps"))
            struct Response: Decodable { let apps: [CatalogApp] }
            apps = try JSONDecoder().decode(Response.self, from: data).apps
            error = nil
        } catch {
            if apps.isEmpty { self.error = "Couldn't load Jace's apps. Pull down to try again." }
        }
    }
}
