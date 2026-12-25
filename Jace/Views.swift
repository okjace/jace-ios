import SwiftUI

private let accent = Color(red: 0x3d / 255, green: 0xdc / 255, blue: 0x84 / 255)

/// First launch: link a Jace account before anything else.
struct LinkAccountView: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image("Logo").resizable().frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            VStack(spacing: 8) {
                Text("Welcome to Jace").font(.largeTitle.bold())
                Text("Link your Jace account to use Jace's apps on your iPhone.")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Button {
                session.link()
            } label: {
                HStack {
                    if session.isWorking { ProgressView().tint(.black) }
                    Text("Link Jace account").font(.headline)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .background(accent, in: Capsule())
            .foregroundStyle(Color(red: 0x0c / 255, green: 0x14 / 255, blue: 0x10 / 255))
            .disabled(session.isWorking)
            if let error = session.error {
                Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
            }
            Spacer()
            Text("No Jace account? You can make one on the next screen.").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(28)
    }
}

/// Jace's home screen: the built-in apps and Jace's web apps. Tap to open one full screen
/// (like a standalone app), or long-press to add it to the iPhone's Home Screen.
struct LauncherView: View {
    @EnvironmentObject private var catalog: Catalog
    @EnvironmentObject private var host: AppHost
    @Environment(\.openURL) private var openURL

    private let columns = [GridItem(.adaptive(minimum: 78), spacing: 14)]

    private var items: [LaunchItem] {
        let replaced = Set(BuiltInApps.all.compactMap(\.replacesWebHost))
        return BuiltInApps.all.map(LaunchItem.native) + catalog.apps.filter { !replaced.contains($0.url.host ?? "") }.map(LaunchItem.web)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let error = catalog.error {
                    Text(error).font(.footnote).foregroundStyle(.secondary).padding()
                }
                LazyVGrid(columns: columns, spacing: 24) {
                    ForEach(items) { item in
                        Button { host.open(item) } label: { LaunchIcon(item: item, running: host.isRunning(item.id)) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button { host.open(item) } label: { Label("Open", systemImage: "arrow.up.forward.app") }
                                Button { openURL(item.homeScreenURL) } label: { Label("Add to Home Screen", systemImage: "plus.app") }
                                if host.isRunning(item.id) {
                                    Button(role: .destructive) { host.close(item.id) } label: { Label("Close app", systemImage: "xmark.circle") }
                                }
                            }
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 16)
                Text("Long-press an app to add it to your iPhone's Home Screen. Those icons open the app inside Jace, so they don't count toward the sideloaded-app limit.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .padding(.horizontal, 28).padding(.bottom, 32)
            }
            .refreshable { await catalog.load() }
            .navigationTitle("Jace")
        }
        .task { if catalog.apps.isEmpty { await catalog.load() } }
    }
}

private struct LaunchIcon: View {
    let item: LaunchItem
    let running: Bool

    var body: some View {
        VStack(spacing: 6) {
            Group {
                switch item {
                case .native(let app):
                    ZStack {
                        app.color
                        Image(systemName: app.symbol).font(.system(size: 28, weight: .semibold)).foregroundStyle(.white)
                    }
                case .web(let app):
                    AsyncImage(url: app.iconUrl) { $0.resizable().scaledToFill() } placeholder: {
                        ZStack { accent.opacity(0.25); Text(String(app.name.prefix(1))).font(.title.bold()) }
                    }
                }
            }
            .frame(width: 62, height: 62)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
            Text(item.name).font(.caption2).lineLimit(1)
            Circle().fill(running ? Color.white.opacity(0.7) : .clear).frame(width: 4, height: 4)
        }
    }
}

/// The linked Jace account.
struct AccountView: View {
    @EnvironmentObject private var session: Session
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                if let profile = session.profile {
                    Section {
                        HStack(spacing: 14) {
                            AsyncImage(url: profile.picture.flatMap(URL.init(string:))) { $0.resizable().scaledToFill() } placeholder: {
                                ZStack { accent.opacity(0.25); Text(String(profile.displayName.prefix(1))).font(.title2.bold()) }
                            }
                            .frame(width: 56, height: 56).clipShape(Circle())
                            VStack(alignment: .leading) {
                                Text(profile.displayName).font(.headline)
                                Text("@\(profile.username)").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("Manage your Jace account") { openURL(Config.baseURL.appendingPathComponent("profile/\(profile.sub)")) }
                        Button("Unlink account", role: .destructive) { session.unlink() }
                    }
                }
                Section {
                    Text("Jace for iPhone updates through SideStore or AltStore.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Account")
        }
    }
}
