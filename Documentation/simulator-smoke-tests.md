# Simulator smoke tests (iOS and tvOS)

A short, repeatable check of the main workflows on both apps. Run it after an upstream merge or any change that touches navigation, item pages or playback. It covers the parts that can be automated. The manual checklist at the end covers the rest.

## What it covers

| # | Workflow | iOS | tvOS | Pass condition |
| --- | --- | --- | --- | --- |
| 1 | First launch and sign-in | yes | yes | Connect to the server, add user `demo` and sign in, then the Home tab appears |
| 2 | Home loads | yes | yes | Home shows items from the server |
| 3 | Movie library and detail | yes | yes | The Movies tab opens, *Caminandes: Llama Drama* opens, a Play button is shown |
| 4 | Series, season and episode | yes | yes | The TV Shows tab opens, *Pioneer One* opens, the episode *Earthfall* can be selected |
| 5 | Search | yes | yes | Typing "Caminandes" in the Search tab returns a result |
| 6 | Playback | opens/closes only | yes | iOS: the player opens and closes back to the detail page. tvOS: the playback clock advances, and Menu returns to the detail page |
| 7 | Downloads list | yes | n/a | Media › Downloads opens the Downloads screen |
| 8 | Settings and switch user | yes | yes | Settings › Switch user shows the user list, and picking `demo` returns to Home |

The tests use the public Jellyfin demo server (`https://demo.jellyfin.org/stable`, user `demo`, no password), the same one upstream's screenshot tests use. If the demo server is down or its catalogue changes, steps 2–6 fail for reasons unrelated to the app. Check the failure screenshots before changing code.

## How it is built

- `Tools/Screenshots/Tests/SmokeTests.swift` is an XCUITest suite. It reuses upstream's screenshot `Robot` helpers (`Tools/Screenshots/Tests/Robots/`) for sign-in, tapping and tvOS focus.
- The `Tests` folder is a synchronized group, so the file is automatically part of both the `Swiftfin iOS Screenshots` and `Swiftfin tvOS Screenshots` targets. Both schemes already list those targets under Test.
- Tests run in name order (`test01`…`test08`) and share the app's persisted session: `test01` signs in, and later tests reuse that session. Each test saves screenshots at its checkpoints in the result bundle.
- The tests work with the fork's tab layout: iOS has Home, TV Shows, Movies, Media and Search, with Settings in Home's toolbar. tvOS has Home, TV Shows, Movies, Search, Media and Settings.

## Running it

Use a scratch DerivedData folder. Keep normal simulator signing (don't pass `CODE_SIGNING_ALLOWED=NO`).

Run the tests on **dedicated simulators**, never on the ones you use day to day. The tests sign in to the demo server and run "Switch user", which would change the session of whatever server that simulator's app is signed in to. Create the simulators once:

```bash
xcrun simctl create "Swiftfin Smoke iPhone 17 Pro Max" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max com.apple.CoreSimulator.SimRuntime.iOS-26-5
```

```bash
xcrun simctl create "Swiftfin Smoke Apple TV 4K" com.apple.CoreSimulator.SimDeviceType.Apple-TV-4K-3rd-generation-4K com.apple.CoreSimulator.SimRuntime.tvOS-27-0
```

For a true first-launch run, delete those two simulators and create them again (`xcrun simctl delete "Swiftfin Smoke iPhone 17 Pro Max"`).

iOS:

```bash
xcodebuild test -project Swiftfin.xcodeproj -scheme Swiftfin -destination 'platform=iOS Simulator,name=Swiftfin Smoke iPhone 17 Pro Max' -derivedDataPath /tmp/swiftfin-smoke -resultBundlePath /tmp/swiftfin-smoke/ios.xcresult -only-testing:'Swiftfin iOS Screenshots/SmokeTests' -skipMacroValidation -skipPackagePluginValidation
```

tvOS. Use arm64 only, because libdovi is arm64-only:

```bash
xcodebuild test -project Swiftfin.xcodeproj -scheme 'Swiftfin tvOS' -destination 'platform=tvOS Simulator,name=Swiftfin Smoke Apple TV 4K' -derivedDataPath /tmp/swiftfin-smoke -resultBundlePath /tmp/swiftfin-smoke/tvos.xcresult -only-testing:'Swiftfin tvOS Screenshots/SmokeTests' -skipMacroValidation -skipPackagePluginValidation ARCHS=arm64
```

To view the checkpoint and failure screenshots, open the `.xcresult` in Xcode, or export them:

```bash
xcrun xcresulttool export attachments --path /tmp/swiftfin-smoke/ios.xcresult --output-path /tmp/swiftfin-smoke/ios-shots
```

## Manual checklist (not automated)

Do these on a real device, or on the tvOS simulator where noted. The iPhone simulator can't render MPV video.

- **Playback on iPhone:** video plays with MPV (the default), AVPlayer and Aether, and seeking works.
- **Captions:** captions sit above the controls when the controls are shown and drop back when they hide. Check this on iPhone in portrait and landscape, and on tvOS.
- **Dimming:** the controls gradient is drawn under the captions.
- **Player prompts:** near the end of an episode the Next-episode prompt appears, intros offer "Skip Intro", and outros don't show a Skip button when a next episode is queued. On tvOS the prompts move up when the controls appear.
- **Picture in Picture:** returning from PiP keeps the same playback session.
- **tvOS Home:** the hero rotates, focus moves through the rows, scroll position is kept, and returning from playback restores focus.
- **iOS downloads:** start a download, then cancel one. A finished download plays offline in airplane mode.
- **Top Shelf (tvOS):** the resume items appear and the deep links open the item or start playback.

## Notes for maintaining the tests

- The demo user's watch history is shared by everyone who uses the demo server. Play buttons can read "Play", "Resume" or "Play Again", and the season rail opens on whichever episode is next. The tests accept any of these instead of relying on a particular episode.
- On tvOS the tab bar is driven with the remote. The tests move focus by the innermost focused label, because containers also report focus. On tvOS, `isSelected` isn't reliable for tabs.
- The tvOS Search tab opens with the on-screen keyboard focused and doesn't expose a search field, so the tests type straight into the keyboard.

## Results, 2026-12-12 (branch `merge/upstream-2026-12-12`)

| Test | iOS (iPhone 17 Pro Max, iOS 26.5) | tvOS (Apple TV 4K, tvOS 27.0) |
| --- | --- | --- |
| 01 Sign-in | pass | pass |
| 02 Home loads | pass | pass |
| 03 Movie library and detail | pass | pass |
| 04 Series, season and episode | pass | pass |
| 05 Search | pass | pass |
| 06 Playback | pass (the player opens and closes; video isn't checked) | pass (the clock advances) |
| 07 Downloads list | pass | n/a |
| 08 Settings and switch user | pass | pass |

**Playback is slow on the demo server, not broken.** At first, test 06 failed on tvOS because the clock stayed at 0:00. The app's logs and network timings show why:

1. With the default Auto bitrate, the app first downloads `Playback/BitrateTest?size=5000000` from the server. Against the demo server this takes about 13 seconds and measures about 3.0 Mbit/s.
2. *Caminandes: Llama Drama* is 3.12 Mbit/s, just over that limit, so `PlaybackInfo` refuses direct play (`TranscodeReasons=ContainerBitrateExceedsLimit`) and returns an HLS transcode.
3. The demo server takes about 10 seconds to produce the first transcoded segment.

That adds up to roughly 25 seconds before the first frame. The test used to give up after 10 seconds and press Back. It now waits 45 seconds and passes. Pre-merge `main` behaves the same way, so the merge didn't cause any of this. On iOS the player sits at 0:00 for the same reason. The iOS test only checks that the player opens and closes, because the iPhone simulator can't render MPV video anyway.

Worth considering separately: a 13-second bitrate test before every playback is noticeable on slow servers. The player shows only a spinner during it.
