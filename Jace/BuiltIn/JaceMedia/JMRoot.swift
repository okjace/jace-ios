import AVFoundation
import SwiftUI
import WebKit

/// Jace Media for iPhone and iPad, all native SwiftUI on Jace Media's app API,
/// with Liquid Glass on iOS 26. Videos (YouTube's too) play in Jace Media's own
/// player. Only going live uses the site, full screen, because it needs the camera
/// through the browser engine.
/// Jace Media inside Jace for iPhone: signs in with your Jace account automatically.
@available(iOS 17.0, *)
struct JMAppRoot: View {
    @StateObject private var session = JMSessionStore()
    @EnvironmentObject private var jace: Session

    var body: some View {
        JMRootView()
            .environmentObject(session)
            .preferredColorScheme(.dark)
            .tint(jmJaceGreen)
            .task {
                // Videos keep their sound when the phone is on silent.
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                await session.loadMe()
                await session.signInWithJace()
                await session.loadFollowing()
            }
            .onChange(of: jace.profile?.sub) { _, _ in Task { await session.signInWithJace() } }
    }
}

@available(iOS 17.0, *)
struct JMRootView: View {
    @EnvironmentObject var session: JMSessionStore
    @State private var tab = "home"
    @State private var showNew = false
    @State private var newAction: NewAction?

    enum NewAction: String, Identifiable {
        case post, upload, live
        var id: String { rawValue }
    }

    var body: some View {
        tabs
            .background(jmJaceBackground)
            // The New tab doesn't open a page: it shows what you can make.
            .onChange(of: tab) { old, new in
                if new == "new" {
                    tab = old
                    showNew = true
                }
            }
            .sheet(isPresented: $showNew) {
                JMNewSheet { action in
                    showNew = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { newAction = action }
                }
                .presentationDetents([.height(320)])
            }
            .sheet(item: Binding(get: { newAction == .live ? nil : newAction }, set: { newAction = $0 })) { a in
                if a == .post { JMComposeView() } else { JMUploadView() }
            }
            .fullScreenCover(item: Binding(get: { newAction == .live ? newAction : nil }, set: { newAction = $0 })) { _ in
                JMSiteScreen(path: "/live/go")
            }
    }

    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 26.0, *) {
            // Liquid Glass tab bar: it shrinks while you scroll, and Search is its own glass button.
            TabView(selection: $tab) {
                Tab("Home", systemImage: "house.fill", value: "home") { JMTabStack { JMHomeView() } }
                Tab("Shorts", systemImage: "play.rectangle.on.rectangle.fill", value: "shorts") { JMTabStack { JMShortsView() } }
                Tab("New", systemImage: "plus.circle.fill", value: "new") { Color.clear }
                Tab("Subscriptions", systemImage: "rectangle.stack.fill", value: "subs") { JMTabStack { JMSubscriptionsView() } }
                Tab("You", systemImage: "person.crop.circle.fill", value: "you") { JMTabStack { JMYouView() } }
                Tab("Search", systemImage: "magnifyingglass", value: "search", role: .search) { JMTabStack { JMSearchView() } }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            TabView(selection: $tab) {
                JMAppTab(title: "Home", icon: "house.fill") { JMHomeView() }.tag("home")
                JMAppTab(title: "Shorts", icon: "play.rectangle.on.rectangle.fill") { JMShortsView() }.tag("shorts")
                Color.clear.tabItem { Label("New", systemImage: "plus.circle.fill") }.tag("new")
                JMAppTab(title: "Subscriptions", icon: "rectangle.stack.fill") { JMSubscriptionsView() }.tag("subs")
                JMAppTab(title: "Search", icon: "magnifyingglass") { JMSearchView() }.tag("search")
                JMAppTab(title: "You", icon: "person.crop.circle.fill") { JMYouView() }.tag("you")
            }
        }
    }
}

/// What you can make: a post, a video, or a live stream.
@available(iOS 17.0, *)
struct JMNewSheet: View {
    @EnvironmentObject var session: JMSessionStore
    let pick: (JMRootView.NewAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New").font(.title2.bold()).padding(.bottom, 4)
            if session.signedIn {
                row("Write a post", "Text and a picture", "square.and.pencil") { pick(.post) }
                row("Upload a video", "From Photos or Files", "arrow.up.circle.fill") { pick(.upload) }
                row("Go live", "Stream your camera or screen", "dot.radiowaves.left.and.right") { pick(.live) }
            } else {
                JMSignInPrompt(text: "Sign in with Jace to post, upload, and go live.")
            }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func row(_ title: String, _ sub: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title3).foregroundStyle(.black).frame(width: 44, height: 44).jmGlassCircle(tint: jmJaceGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(sub).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(12)
            .jmGlass(in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}

/// A tab's own navigation stack, so going back stays inside the tab.
@available(iOS 17.0, *)
struct JMTabStack<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack {
            content()
                .background(jmJaceBackground)
                .navigationDestination(for: JMRoute.self) { jmDestination($0) }
        }
    }
}

@available(iOS 17.0, *)
struct JMAppTab<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        JMTabStack(content: content).tabItem { Label(title, systemImage: icon) }
    }
}

let jmSite = URL(string: "https://jace-media.vercel.app")!
/// Jace Media inside Jace for iPhone.
let jmAppVersion = "jace-ios"

/// The site in the app: only for going live (it needs the camera through the browser engine).
@available(iOS 17.0, *)
struct JMWebView: UIViewRepresentable {
    var start: URL = jmSite

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.applicationNameForUserAgent = "JaceMediaApp/\(jmAppVersion) (iOS)"

        // What the website can ask the app (window.JaceMediaApp), the same as on Android.
        let bridge = """
        window.JaceMediaApp = {
          version: () => "\(jmAppVersion)",
          platform: () => "ios",
        };
        """
        config.userContentController.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(context.coordinator, name: "jaceMediaApp")

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0x11 / 255, green: 0x13 / 255, blue: 0x17 / 255, alpha: 1)
        web.scrollView.backgroundColor = web.backgroundColor
        web.allowsBackForwardNavigationGestures = true
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        if #available(iOS 16.4, *) { web.isInspectable = true }

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.reload(_:)), for: .valueChanged)
        web.scrollView.refreshControl = refresh
        context.coordinator.web = web

        web.load(URLRequest(url: start))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var web: WKWebView?
        /// Sites that stay inside the app: Jace Media and Jace (for signing in).
        private let inside: Set<String> = ["jace-media.vercel.app", "jaceo.vercel.app"]

        @objc func reload(_ sender: UIRefreshControl) {
            web?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { sender.endRefreshing() }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            // Pages and players inside the page (YouTube's player, Jace's videos) load normally.
            if action.targetFrame?.isMainFrame == false { return decisionHandler(.allow) }
            if url.scheme == "https", let host = url.host, inside.contains(host) {
                // Downloads (Jace videos) go to Safari, which saves them to Files.
                if url.query?.contains("download=") == true {
                    UIApplication.shared.open(url)
                    return decisionHandler(.cancel)
                }
                return decisionHandler(.allow)
            }
            if url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" { return decisionHandler(.allow) }
            // Everything else opens outside the app.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        }

        /// Links that open a new window (target=_blank) open outside the app, or here if they're Jace Media's.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                if let host = url.host, inside.contains(host) { webView.load(URLRequest(url: url)) } else { UIApplication.shared.open(url) }
            }
            return nil
        }

        /// Going live: Jace Media's page may use the camera and microphone (iOS asks you the first time).
        @available(iOS 15.0, *)
        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(inside.contains(origin.host) ? .grant : .deny)
        }

        /// confirm() and alert() from the website (e.g. "Delete this post?").
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
            jmPresent(alert, from: webView)
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
            jmPresent(alert, from: webView)
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(alert.textFields?.first?.text) })
            jmPresent(alert, from: webView)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let web else { return }
            _ = body
            _ = web
        }
    }
}

/// Update checks. AltStore and SideStore install updates from Jace Media's
/// source; this tells you when one is ready and opens them.

@available(iOS 17.0, *)
func jmPresent(_ alert: UIAlertController, from view: UIView) {
    var top = view.window?.rootViewController
    while let next = top?.presentedViewController { top = next }
    top?.present(alert, animated: true)
}
