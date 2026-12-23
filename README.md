# Jace for iPhone

All of Jace's apps in one iPhone app, signed in with your Jace account.

- **Jace's own home screen:** built-in native apps (like Notes) and Jace's web apps (Jace Games, Jace Social, Jace Recipes…; listed from https://jace.company/api/apps, so new ones show up without an update). Each opens full screen like a standalone app; to leave it, close Jace from the app switcher and reopen it. To add one, see [ADDING_APPS.md](ADDING_APPS.md).
- **Jace Social, native:** friends, chats, servers, voice and calls in Liquid Glass. It's the same app as Jace Social for iPhone, from the [JaceSocialKit](https://github.com/okjace/jace-social/tree/main/ios/JaceSocialKit) Swift package (added in `project.yml`); it signs in with your Jace account and shares that sign-in with OneClient's friends.
- **Add to Home Screen:** long-press any app to give it its own iPhone Home Screen icon that opens it inside Jace. These are Web Clips (installed with a profile from https://jace.company/api/ios/webclip), not separate apps, so they don't count toward iOS's 3-app sideload limit and never expire. Remove them in Settings → General → VPN & Device Management.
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
