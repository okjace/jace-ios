# Adding an app to Jace for iPhone

Jace for iPhone has its own home screen. Every app on it opens full screen like a standalone app (no browser bars), keeps running in the background, and closes back to Jace with the home bar. People can also long-press any app to add it to the iPhone's Home Screen; those icons open the app inside Jace, so they never count toward iOS's sideloaded-app limit.

There are two kinds of apps.

## 1. A web app (no iPhone code)

If the app runs on the web, it shows up automatically. Jace lists every project of Jace's (owned by @okjace or Jace Official) that has an https **website URL**, with the project's **icon**, from https://jace.company/api/apps.

- On jace.company, open the project, and set its **Website** to the app's https address and upload a square PNG **icon** (at least 180×180; PNG or JPEG, used for the Home Screen icon).
- Make the site work well full screen on a phone: `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">`, respect `env(safe-area-inset-*)`, no horizontal scrolling.
- If it signs in with Jace, nothing extra is needed: it's an official Jace app, so people already signed in to Jace are signed in straight away.

## 2. A native built-in app (Swift, inside this repo)

1. Make a folder `Jace/BuiltIn/<Name>/` (or a single file like `Jace/BuiltIn/NotesApp.swift`).
2. Add the app's views (SwiftUI, iOS 16+), and a `MiniApp`:

   ```swift
   enum MyApp {
       static let app = MiniApp(
           id: "my-app",                 // lowercase letters, numbers, dashes; unique; never change it
           name: "My App",
           symbol: "sparkles",          // an SF Symbol for the icon
           color: .purple,              // the icon's background
           description: "What it does."
       ) {
           MyAppRootView()              // gets the whole screen; Jace adds only the home bar
       }
   }
   ```
3. List it in `BuiltInApps.all` in `Jace/BuiltIn/MiniApp.swift`.
4. Keep it self-contained: store its data under its own keys (for example `UserDefaults` keys starting with `jace.<id>.`), and use its own `NavigationStack` if it has more than one screen. For the signed-in Jace account, read `Session` from the environment (`@EnvironmentObject var session: Session`).
5. Release: commit, then `git tag -a v1.x.y -m "Add My App" && git push origin main v1.x.y`. GitHub builds the IPA and updates the SideStore/AltStore source; phones see the update.

There's no Mac needed: the Xcode project is generated from `project.yml` on GitHub's Mac runner.
