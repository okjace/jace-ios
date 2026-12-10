import Foundation

/// Jace's apps that open on the web, from https://jace.company/api/apps.
struct CatalogApp: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let url: URL
    let iconUrl: URL?
}

@MainActor
final class Catalog: ObservableObject {
    @Published private(set) var apps: [CatalogApp] = []
    @Published private(set) var isLoading = false
    @Published private(set) var error: String?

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
