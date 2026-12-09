# Jace for iPhone

All of Jace's apps in one iPhone app, signed in with your Jace account.

- **Apps:** Jace's apps that run on the web (Jace Games, Jace Social, Jace Recipes…), opened full screen inside Jace. The list comes from https://jace.company/api/apps, so new apps show up without an update.
- **Add to Home Screen:** gives any of them its own Home Screen icon. These are web apps (Web Clips, installed with a profile from https://jace.company/api/ios/webclip), so they don't count toward iOS's 3-app sideload limit and never expire. Remove them in Settings → General → VPN & Device Management.
- **Your Jace account:** linked with "Sign in with Jace" (OAuth 2.0 + PKCE, no secret in the app); the token is kept in the Keychain.

## Install with SideStore or AltStore

Add this source in SideStore/AltStore (Sources → +):

```
https://raw.githubusercontent.com/okjace/jace-ios/main/altstore/source.json
```

Then install **Jace** from it. Updates appear there automatically.

## Releasing

Push a tag: `git tag -a v1.0.1 -m "What changed" && git push origin v1.0.1`. The Release workflow builds an unsigned `Jace.ipa` on a GitHub Mac runner, attaches it to a GitHub release, and adds the version to `altstore/source.json`. SideStore/AltStore sign it with your own Apple ID when installing.

There's no Xcode project in the repo: it's generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen && xcodegen generate`).
