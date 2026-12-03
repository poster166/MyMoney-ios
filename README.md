# My Money — native iOS packaging

This repository builds an unsigned iOS app containing the My Money offline interface in a WKWebView, plus an App Intents Quick Add action for Shortcuts/Siri.

## Build
GitHub Actions runs XcodeGen and xcodebuild on a macOS runner, then uploads an unsigned IPA artifact. It must be signed before iOS will install it.

## Important
- This workflow does not require paid Apple Developer membership to compile.
- The unsigned artifact is not installable until a compatible signing tool signs it.
- Free Apple provisioning generally expires after seven days; verify current AltLoad support and signing limits before relying on it.
- The app's HTML interface must be present at MyMoney/MyMoney.html. Quick Add requires that page to expose window.receiveNativeEntries and post a nativeReady message; do not treat Shortcuts syncing as verified until tested on-device.
- This is a native app container around the existing web UI, not a full SwiftUI rewrite.
