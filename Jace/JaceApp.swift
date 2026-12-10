import SwiftUI

@main
struct JaceApp: App {
    @StateObject private var session = Session()
    @StateObject private var catalog = Catalog()
    @StateObject private var host = AppHost()
    @State private var restored = false

    var body: some Scene {
        WindowGroup {
            Group {
                if !restored {
                    ProgressView()
                } else if session.isLinked {
                    ZStack {
                        TabView {
                            LauncherView().tabItem { Label("Apps", systemImage: "square.grid.2x2") }
                            AccountView().tabItem { Label("Account", systemImage: "person.crop.circle") }
                        }
                        RunningAppsLayer()
                    }
                } else {
                    LinkAccountView()
                }
            }
            .environmentObject(session)
            .environmentObject(catalog)
            .environmentObject(host)
            // company.jace.hub://app/<id> (from a Home Screen icon) opens that app inside Jace.
            .onOpenURL { url in
                guard url.scheme == Config.callbackScheme, url.host == "app" else { return }
                let id = url.lastPathComponent
                Task {
                    if let app = BuiltInApps.all.first(where: { $0.id == id }) {
                        host.open(.native(app))
                    } else {
                        if catalog.apps.isEmpty { await catalog.load() }
                        if let app = catalog.apps.first(where: { $0.id == id }) { host.open(.web(app)) }
                    }
                }
            }
            .tint(Color(red: 0x3d / 255, green: 0xdc / 255, blue: 0x84 / 255))
            .preferredColorScheme(.dark)
            .task {
                await session.restore()
                restored = true
            }
        }
    }
}
