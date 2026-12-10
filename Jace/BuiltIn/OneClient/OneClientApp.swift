import SwiftUI

/// Jace OneClient on iPhone: a companion to the Minecraft launcher on your computer.
/// Check servers, look up players and see Minecraft versions. Everything stays on this iPhone.
enum OneClientApp {
    static let app = MiniApp(
        id: "oneclient",
        name: "OneClient",
        symbol: "cube.fill",
        color: Color(red: 0.16, green: 0.55, blue: 0.36),
        description: "Check Minecraft servers, look up players and see new versions. A companion to Jace OneClient on your computer."
    ) {
        OneClientHome()
    }

    /// Where the launcher's source and downloads are.
    static let projectURL = URL(string: "https://github.com/okjace/jace-oneclient")!

    /// Settings for this app start with this.
    static let keyPrefix = "jace.oneclient."
}

private struct OneClientHome: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ServersView() } label: {
                        row("Servers", "Is it online, who's playing, which version", "server.rack", .green)
                    }
                    NavigationLink { PlayersView() } label: {
                        row("Players", "Skins and player IDs from a Minecraft name", "person.crop.square", .blue)
                    }
                    NavigationLink { VersionsView() } label: {
                        row("Minecraft versions", "Every release and snapshot", "clock.arrow.circlepath", .orange)
                    }
                }

                Section {
                    Link(destination: OneClientApp.projectURL) {
                        row("Jace OneClient on GitHub", "Builds for Windows, macOS and Linux", "arrow.down.circle", .purple)
                    }
                    ShareLink(item: OneClientApp.projectURL, subject: Text("Jace OneClient"),
                              message: Text("Jace OneClient, a free Minecraft launcher")) {
                        row("Send it to your computer", "Share the link to open it there", "laptopcomputer.and.arrow.down", .gray)
                    }
                } header: {
                    Text("Get the launcher")
                } footer: {
                    Text("Jace OneClient is free software under the GPL, a fork of OneClient by Polyfrost. Not affiliated with Mojang or Microsoft.")
                }

                // room for Jace's home bar
                Color.clear.frame(height: 24).listRowBackground(Color.clear)
            }
            .navigationTitle("OneClient")
        }
    }

    private func row(_ title: String, _ detail: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(.primary)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Small helpers shared by the OneClient screens.
enum OneClientStore {
    static func load<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        guard let data = UserDefaults.standard.data(forKey: OneClientApp.keyPrefix + key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: OneClientApp.keyPrefix + key)
        }
    }
}
