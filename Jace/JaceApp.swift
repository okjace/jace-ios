import SwiftUI

@main
struct JaceApp: App {
    @StateObject private var session = Session()
    @StateObject private var catalog = Catalog()
    @State private var restored = false

    var body: some Scene {
        WindowGroup {
            Group {
                if !restored {
                    ProgressView()
                } else if session.isLinked {
                    TabView {
                        AppsView().tabItem { Label("Apps", systemImage: "square.grid.2x2") }
                        AccountView().tabItem { Label("Account", systemImage: "person.crop.circle") }
                    }
                } else {
                    LinkAccountView()
                }
            }
            .environmentObject(session)
            .environmentObject(catalog)
            .tint(Color(red: 0x3d / 255, green: 0xdc / 255, blue: 0x84 / 255))
            .preferredColorScheme(.dark)
            .task {
                await session.restore()
                restored = true
            }
        }
    }
}
