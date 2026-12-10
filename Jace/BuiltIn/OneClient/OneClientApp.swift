import SwiftUI

/// Jace OneClient on iPhone: a companion to the Minecraft launcher on your computer.
/// Check servers, look up players and see Minecraft versions. Everything stays on this iPhone.
enum OneClientApp {
    static let app = MiniApp(
        id: "oneclient",
        name: "OneClient",
        symbol: "cube.fill",
        color: Color(red: 0.16, green: 0.55, blue: 0.36),
        description: "Your Minecraft friends, servers, players and versions. A companion to Jace OneClient on your computer."
    ) {
        OneClientHome()
    }

    /// Where the launcher's source and downloads are.
    static let projectURL = URL(string: "https://github.com/okjace/jace-oneclient")!

    /// Settings for this app start with this.
    static let keyPrefix = "jace.oneclient."
}

private struct OneClientHome: View {
    @ObservedObject private var social = JaceSocialClient.shared
    @ObservedObject private var servers = ServersModel.shared
    @State private var latest: VersionManifest.Latest?
    @State private var showingSettings = false
    @State private var quickAddress = ""
    @State private var quickResult: PingResult?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                OneClientBackdrop()
                ScrollView {
                    OneClientGlassGroup(spacing: 16) {
                        VStack(alignment: .leading, spacing: 18) {
                            header
                            accountCard
                            if !social.onlineFriends.isEmpty { onlineNow }
                            quickCheck
                            LazyVGrid(columns: columns, spacing: 14) { tiles }
                            if !servers.servers.isEmpty { yourServers }
                            if let latest { latestCard(latest) }
                            launcherCard
                            Text("Jace OneClient is free software under the GPL, a fork of OneClient by Polyfrost. Not affiliated with Mojang or Microsoft.")
                                .font(.caption2).foregroundStyle(.white.opacity(0.45))
                                .padding(.horizontal, 4)
                            Color.clear.frame(height: 30)
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .refreshable { await refresh() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await refresh() }
            .sheet(isPresented: $showingSettings) { OneClientSettings(servers: servers) }
        }
        .tint(.white)
    }

    private func refresh() async {
        async let friends: Void = social.refresh()
        async let pings: Void = servers.refreshAll()
        async let versions: Void = loadLatest()
        _ = await (friends, pings, versions)
    }

    private func loadLatest() async {
        struct Manifest: Decodable { let latest: VersionManifest.Latest }
        guard let url = URL(string: "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else { return }
        latest = manifest.latest
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.65))
                Text("OneClient").font(.largeTitle.bold()).foregroundStyle(.white)
            }
            Spacer()
            GlassIconButton(symbol: "gearshape.fill", label: "Settings") { showingSettings = true }
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = hour < 5 ? "Up late" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        if let name = social.me?.name { return "\(part), \(name)" }
        return part
    }

    @ViewBuilder private var accountCard: some View {
        if let me = social.me {
            NavigationLink { FriendsView() } label: {
                HStack(spacing: 14) {
                    Avatar(person: me, size: 54)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(me.minecraft_name ?? me.name).font(.headline).foregroundStyle(.white)
                        Text(friendSummary).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                    if !social.incoming.isEmpty {
                        Label("\(social.incoming.count)", systemImage: "person.badge.plus")
                            .font(.caption.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .oneClientGlassCapsule(tint: .orange)
                    }
                }
                .padding(16)
            }
            .buttonStyle(.plain)
            .oneClientGlass(cornerRadius: 24, interactive: true)
        } else {
            NavigationLink { FriendsView() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "person.2.circle.fill").font(.system(size: 42)).foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("See your friends").font(.headline).foregroundStyle(.white)
                        Text("Sign in to Jace Social: who's online, what they're playing, and chat")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.5))
                }
                .padding(16)
            }
            .buttonStyle(.plain)
            .oneClientGlass(cornerRadius: 24, tint: .green, interactive: true)
        }
    }

    private var friendSummary: String {
        let playing = social.friends.filter(\.isPlaying).count
        let online = social.onlineFriends.count
        if playing > 0 { return "\(playing) playing, \(online) online" }
        if online > 0 { return "\(online) of \(social.friends.count) friends online" }
        return social.friends.isEmpty ? "No friends yet" : "\(social.friends.count) friends, nobody online"
    }

    private var onlineNow: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Online now")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(social.onlineFriends) { friend in
                        NavigationLink { FriendDetailView(person: friend) } label: {
                            VStack(spacing: 6) {
                                Avatar(person: friend, size: 58)
                                Text(friend.name).font(.caption.weight(.medium)).foregroundStyle(.white).lineLimit(1)
                                Text(friend.isPlaying ? "Playing" : "Online").font(.caption2).foregroundStyle(.white.opacity(0.6))
                            }
                            .frame(width: 76)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                        .oneClientGlass(cornerRadius: 20, interactive: true)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var quickCheck: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.6))
                TextField("Check a server, like play.example.com", text: $quickAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(.URL).submitLabel(.go)
                    .foregroundStyle(.white)
                    .onSubmit(check)
                if case .checking = quickResult { ProgressView().tint(.white) }
            }
            switch quickResult {
            case .online(let status):
                HStack(spacing: 10) {
                    Circle().fill(.green).frame(width: 9, height: 9)
                    Text("Online · \(status.online)/\(status.max) players · \(status.latency) ms")
                        .font(.callout.weight(.medium)).foregroundStyle(.white)
                    Spacer()
                    Button("Save") { Task { await servers.add(quickAddress); quickAddress = ""; quickResult = nil } }
                        .font(.callout.bold()).foregroundStyle(.white)
                }
                if !status.motd.isEmpty {
                    Text(status.motd).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(2)
                }
            case .offline(let why):
                Text(why).font(.callout).foregroundStyle(.red.opacity(0.9))
            default:
                EmptyView()
            }
        }
        .padding(16)
        .oneClientGlass(cornerRadius: 22)
    }

    private func check() {
        let address = quickAddress
        guard ServerPing.split(address) != nil else { return }
        quickResult = .checking
        Task {
            do { quickResult = .online(try await ServerPing.fetch(address)) } catch { quickResult = .offline(error.localizedDescription) }
        }
    }

    @ViewBuilder private var tiles: some View {
        tile("Friends", social.isSignedIn ? "\(social.onlineFriends.count) online" : "Sign in", "person.2.fill", .green) { FriendsView() }
        tile("Servers", servers.servers.isEmpty ? "Add your servers" : "\(servers.servers.count) saved", "server.rack", .teal) { ServersView() }
        tile("Players", "Skins and IDs", "person.crop.square.fill", .blue) { PlayersView() }
        tile("Versions", latest.map { "Latest \($0.release)" } ?? "Every release", "clock.arrow.circlepath", .orange) { VersionsView() }
    }

    private func tile<Destination: View>(_ title: String, _ detail: String, _ symbol: String, _ color: Color,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.white)
                    Text(detail).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .buttonStyle(.plain)
        .oneClientGlass(cornerRadius: 24, interactive: true)
    }

    private var yourServers: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Your servers")
            VStack(spacing: 0) {
                ForEach(servers.servers.prefix(4), id: \.self) { address in
                    HStack(spacing: 10) {
                        Circle().fill(color(for: servers.results[address])).frame(width: 9, height: 9)
                        Text(address).font(.callout.weight(.medium)).foregroundStyle(.white).lineLimit(1)
                        Spacer()
                        Text(summary(for: servers.results[address])).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.vertical, 10)
                    if address != servers.servers.prefix(4).last { Divider().overlay(Color.white.opacity(0.12)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
            .oneClientGlass(cornerRadius: 22)
        }
    }

    private func color(for result: PingResult?) -> Color {
        switch result {
        case .online: return .green
        case .offline: return .red
        default: return .gray
        }
    }

    private func summary(for result: PingResult?) -> String {
        switch result {
        case .online(let status): return "\(status.online)/\(status.max) · \(status.latency) ms"
        case .offline: return "Offline"
        default: return "Checking…"
        }
    }

    private func latestCard(_ latest: VersionManifest.Latest) -> some View {
        NavigationLink { VersionsView() } label: {
            HStack(spacing: 14) {
                Image(systemName: "sparkles").font(.title2).foregroundStyle(.yellow)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Minecraft \(latest.release)").font(.headline).foregroundStyle(.white)
                    Text(latest.snapshot == latest.release ? "The newest release" : "Newest snapshot: \(latest.snapshot)")
                        .font(.caption).foregroundStyle(.white.opacity(0.65))
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.5))
            }
            .padding(16)
        }
        .buttonStyle(.plain)
        .oneClientGlass(cornerRadius: 22, tint: .yellow, interactive: true)
    }

    private var launcherCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "desktopcomputer").font(.title2).foregroundStyle(.white)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Jace OneClient on your computer").font(.headline).foregroundStyle(.white)
                    Text("Windows, macOS and Linux").font(.caption).foregroundStyle(.white.opacity(0.65))
                }
            }
            HStack(spacing: 10) {
                Link(destination: OneClientApp.projectURL) {
                    Label("Get it", systemImage: "arrow.down.circle.fill").font(.callout.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .oneClientGlassCapsule(tint: .purple, interactive: true)
                ShareLink(item: OneClientApp.projectURL, subject: Text("Jace OneClient"),
                          message: Text("Jace OneClient, a free Minecraft launcher")) {
                    Label("Send to computer", systemImage: "square.and.arrow.up").font(.callout.bold()).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .oneClientGlassCapsule(interactive: true)
            }
        }
        .padding(16)
        .oneClientGlass(cornerRadius: 24)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6)).padding(.leading, 4)
    }
}

/// Account and saved things.
private struct OneClientSettings: View {
    @ObservedObject var servers: ServersModel
    @ObservedObject private var social = JaceSocialClient.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Jace Social") {
                    if let me = social.me {
                        HStack(spacing: 12) {
                            Avatar(person: me, size: 40)
                            VStack(alignment: .leading) {
                                Text(me.name).font(.headline)
                                if let handle = me.handle { Text("@\(handle)").font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                        Button("Sign out of Jace Social", role: .destructive) { social.signOut() }
                    } else {
                        Button("Sign in with Jace") { social.signIn() }
                    }
                }
                Section {
                    Button("Forget saved servers", role: .destructive) { servers.removeAll() }
                        .disabled(servers.servers.isEmpty)
                    Button("Forget recent players", role: .destructive) {
                        UserDefaults.standard.removeObject(forKey: OneClientApp.keyPrefix + "players")
                    }
                } header: {
                    Text("On this iPhone")
                } footer: {
                    Text("Servers and recent players are saved only on this iPhone.")
                }
                Section("About") {
                    Link("Jace OneClient on GitHub", destination: OneClientApp.projectURL)
                    Link("Jace Social on the web", destination: JaceSocialClient.baseURL.appendingPathComponent("app"))
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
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
