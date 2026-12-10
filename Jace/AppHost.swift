import SwiftUI
import WebKit

/// Something on Jace's home screen: a native built-in app, or one of Jace's web apps.
enum LaunchItem: Identifiable {
    case native(MiniApp)
    case web(CatalogApp)

    var id: String {
        switch self {
        case .native(let app): return app.id
        case .web(let app): return app.id
        }
    }

    var name: String {
        switch self {
        case .native(let app): return app.name
        case .web(let app): return app.name
        }
    }

    /// Opening this in Safari offers a Home Screen icon that opens this app inside Jace.
    var homeScreenURL: URL {
        var c = URLComponents(url: Config.baseURL.appendingPathComponent("api/ios/webclip"), resolvingAgainstBaseURL: false)!
        switch self {
        case .native(let app): c.queryItems = [.init(name: "native", value: app.id), .init(name: "name", value: app.name)]
        case .web(let app): c.queryItems = [.init(name: "app", value: app.id), .init(name: "open", value: "jace")]
        }
        return c.url!
    }
}

/// Which apps are running and which one is in front. Running apps stay loaded (like iOS keeps
/// apps in the background), so switching back picks up where you left off.
@MainActor
final class AppHost: ObservableObject {
    @Published private(set) var running: [LaunchItem] = []
    @Published private(set) var activeID: String?

    func open(_ item: LaunchItem) {
        if !running.contains(where: { $0.id == item.id }) { running.append(item) }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { activeID = item.id }
    }

    func goHome() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) { activeID = nil }
    }

    func close(_ id: String) {
        if activeID == id { goHome() }
        running.removeAll { $0.id == id }
    }

    func isRunning(_ id: String) -> Bool { running.contains { $0.id == id } }
}

/// The open app, full screen over Jace's home screen.
struct RunningAppsLayer: View {
    @EnvironmentObject private var host: AppHost

    var body: some View {
        ZStack {
            ForEach(host.running) { item in
                let active = host.activeID == item.id
                AppWindow(item: item)
                    .opacity(active ? 1 : 0)
                    .scaleEffect(active ? 1 : 0.88)
                    .allowsHitTesting(active)
                    .zIndex(active ? 1 : 0)
            }
        }
    }
}

/// One app, full screen like a standalone app. There's no way back inside Jace on purpose:
/// to leave, close Jace from the app switcher; reopening it starts on Jace's home screen.
private struct AppWindow: View {
    let item: LaunchItem

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch item {
            case .native(let app): app.makeView()
            case .web(let app): WebAppContent(url: app.url).ignoresSafeArea(edges: .bottom)
            }
        }
    }
}

/// A web app with no browser bars, like a standalone app.
private struct WebAppContent: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.allowsBackForwardNavigationGestures = true
        view.scrollView.contentInsetAdjustmentBehavior = .automatic
        view.isOpaque = false
        view.backgroundColor = .black
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
}
