import SwiftUI

/// Jace Media on Jace for iPhone: videos, Shorts, and posts from everywhere, with no ads.
/// The same native app as Jace Media for iPhone (https://jace-media.vercel.app), signed in with
/// your Jace account automatically. Its code is in this folder, with names starting "JM".
enum JaceMediaApp {
    static let app = MiniApp(
        id: "jace-media",
        name: "Jace Media",
        symbol: "play.rectangle.on.rectangle.fill",
        color: Color(red: 0x3d / 255, green: 0xdc / 255, blue: 0x84 / 255),
        description: "YouTube, Jace videos, Shorts, and posts from Jace, Bluesky, Mastodon and more, with no ads."
    ) {
        if #available(iOS 17.0, *) {
            JMAppRoot()
        } else {
            VStack(spacing: 12) {
                Image(systemName: "play.rectangle.on.rectangle.fill").font(.system(size: 44))
                Text("Jace Media needs iOS 17 or newer.").font(.headline)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0x11 / 255, green: 0x13 / 255, blue: 0x17 / 255))
        }
    }

    /// Settings for this app start with this.
    static let keyPrefix = "jace.jace-media."
}
