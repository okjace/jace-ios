import SwiftUI

/// A native app built into Jace. It shows on Jace's home screen next to the web apps and opens
/// full screen like a standalone app. To add one: make a folder in Jace/BuiltIn/ with a view and
/// a `static let app = MiniApp(...)`, then list it in `BuiltInApps.all` below.
struct MiniApp: Identifiable {
    /// Stable, lowercase, dashes only (used in links: company.jace.hub://app/<id>). Must not clash with a web app.
    let id: String
    let name: String
    /// An SF Symbol for the icon.
    let symbol: String
    /// The icon's background colour.
    let color: Color
    let description: String
    /// The app's first screen. It gets the whole screen; Jace adds only the home bar at the bottom.
    let makeView: () -> AnyView

    init<V: View>(id: String, name: String, symbol: String, color: Color, description: String, @ViewBuilder view: @escaping () -> V) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.color = color
        self.description = description
        self.makeView = { AnyView(view()) }
    }
}

enum BuiltInApps {
    /// Every built-in app, in home screen order.
    static let all: [MiniApp] = [
        NotesApp.app,
        OneClientApp.app,
        JaceMediaApp.app,
    ]
}
