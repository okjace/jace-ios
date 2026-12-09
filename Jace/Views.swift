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

/// Jace's apps: tap to open inside Jace, or add one to the Home Screen.
struct AppsView: View {
    @EnvironmentObject private var catalog: Catalog
    @Environment(\.openURL) private var openURL
    @State private var open: CatalogApp?

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 18)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if let error = catalog.error {
                    Text(error).foregroundStyle(.secondary).padding()
                }
                LazyVGrid(columns: columns, spacing: 22) {
                    ForEach(catalog.apps) { app in
                        Button { open = app } label: { AppIcon(app: app) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button { open = app } label: { Label("Open", systemImage: "arrow.up.forward.app") }
                                Button { openURL(app.homeScreenURL) } label: { Label("Add to Home Screen", systemImage: "plus.app") }
                            }
                    }
                }
                .padding(20)
                if !catalog.apps.isEmpty {
                    VStack(spacing: 6) {
                        Button { openURL(Catalog.allHomeScreenURL) } label: {
                            Label("Add all to Home Screen", systemImage: "square.grid.2x2")
                        }
                        Text("Home Screen icons are web apps: they don't count toward iOS's sideloaded-app limit and never expire. Safari asks you to allow them, then install them in Settings → Profile Downloaded.")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24).padding(.bottom, 32)
                }
            }
            .refreshable { await catalog.load() }
            .navigationTitle("Apps")
            .fullScreenCover(item: $open) { WebAppView(app: $0) }
        }
        .task { if catalog.apps.isEmpty { await catalog.load() } }
    }
}

private struct AppIcon: View {
    let app: CatalogApp

    var body: some View {
        VStack(spacing: 8) {
            AsyncImage(url: app.iconUrl) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ZStack {
                    accent.opacity(0.25)
                    Text(String(app.name.prefix(1))).font(.title.bold())
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            Text(app.name).font(.caption).lineLimit(1)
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
