import JaceSocialKit
import SwiftUI

/// Jace Social on Jace for iPhone: the same native app as Jace Social for iPhone (friends, chats,
/// servers, voice and calls, in Liquid Glass), from the JaceSocialKit package in the jace-social
/// repository. It signs in with your Jace account ("Continue as @you") and shares its sign-in with
/// OneClient's Jace Social friends (the same Keychain item), so signing in to one signs in both.
enum JaceSocialApp {
    static let app = MiniApp(
        id: "jace-social",
        name: "Jace Social",
        symbol: "bubble.left.and.bubble.right.fill",
        color: Color(red: 0x3d / 255, green: 0xdc / 255, blue: 0x84 / 255),
        description: "Friends, chats, servers, voice and calls - with Minecraft built in.",
        replacesWebHost: "jace-social.vercel.app"
    ) {
        JaceSocialHome()
    }

    /// The Jace Social sign-in, kept in Jace's Keychain (OneClient's friends use the same one).
    static let tokenKey = "jace.oneclient.social_token"
}

private struct JaceSocialHome: View {
    @EnvironmentObject private var session: Session

    var body: some View {
        JaceSocialRootView(host: .embedded(
            in: "Jace",
            keychainService: "company.jace.hub",
            tokenKey: JaceSocialApp.tokenKey,
            callbackScheme: Config.callbackScheme,
            jaceAccountName: session.profile?.username
        ))
    }
}
