import SwiftUI
import WebKit

/// One of Jace's apps, full screen inside Jace, with a close button.
struct WebAppView: View {
    let app: CatalogApp
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            WebView(url: app.url)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(app.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button { openURL(app.homeScreenURL) } label: { Label("Add to Home Screen", systemImage: "plus.app") }
                            Button { openURL(app.url) } label: { Label("Open in Safari", systemImage: "safari") }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
        }
    }
}

private struct WebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.allowsBackForwardNavigationGestures = true
        view.isOpaque = false
        view.backgroundColor = .black
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
}
