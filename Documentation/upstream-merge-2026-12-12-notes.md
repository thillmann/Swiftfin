# Upstream merge 2026-12-12

## 1. Status

| | |
| --- | --- |
| Worktree | `/Users/timohillmann/dev/swiftfin/.claude/worktrees/upstream-merge-2026-12-12` |
| Branch | `merge/upstream-2026-12-12` (based on local `main` at `4a24c7f9b`) |
| Upstream commits merged | 8 (`9a8666eef..97aca4cb2`) |
| Merge committed | Yes: `Merge upstream/main into fork`. Git merged everything automatically with no conflicts. |
| iOS simulator build (iPhone 17 Pro Max) | Succeeded. The destination had to name the simulator by ID (`3FC11577-…`, iOS 26.5): `name=iPhone 17 Pro Max` alone looks for iOS 27.0, where that device doesn't exist. |
| tvOS simulator build (Apple TV 4K 3rd gen, arm64) | Succeeded |

Note: local `main` is 3 commits ahead of `origin/main` (`7c7cb250a`, `f09ce9cb9`, `4a24c7f9b` have not been pushed). This branch is based on local `main`, so it contains them. The checkout had no uncommitted changes.

## 2. What upstream changed

**Features**
- Add TV Channels to Collections (#2504)
- Keep the order of Collection and Playlist items (#2503). This also removes the empty `init() {}` from `MediaPlaybackConfiguration` and tidies the `SwizzleDefaults.resolve` return type.
- Build out the shared `ItemView`'s default focus on tvOS: `FocusCoordinator(waitingFor:)`, plus action-bar and action-button focus (#2499)

**Refactors**
- None besides the small ones in #2503 above.

**tvOS fixes**
- The default focus work in #2499 (shared `ItemView` only. The fork's `PlatformItemView` is unchanged.)

**Player fixes**
- Show the iPad status bar while the player controls are visible (#2506). This changes `.prefersStatusBarHidden(UIDevice.isPad || !viewState.isPresentingControls)` to `.prefersStatusBarHidden(!viewState.isPresentingControls)`.

**Layout fixes**
- Fix the episode content layout in `SeriesEpisodeContentGroup+EpisodeCard` (#2496)

**Translations**
- 3 Weblate commits (Danish, Greek, French)

## 3. Auto-resolved files

Git merged everything without conflicts. The files below are ones both sides had changed since the last merge base, or that matter to the fork:

| File | What happened | Why it is safe |
| --- | --- | --- |
| `Shared/Views/VideoPlayer/VideoPlayer.swift` | Upstream's iPad status-bar one-liner applied next to the fork's PiP and prompt changes. | It touches a different line from the fork's changes. On iPhone the behaviour is unchanged. |
| `Shared/Objects/MediaPlayerManager/MediaPlaybackConfiguration.swift` | Upstream removed `init() {}`. The fork's `offlineRecordID` property is kept. | Every stored property has a default, so `MediaPlaybackConfiguration()` still compiles. The fork's 6 call sites use it. |
| `Shared/Views/ItemView/ItemView.swift` | Took upstream's `FocusCoordinator(waitingFor:)`. | The fork's earlier edits to this file are elsewhere in it. |
| `Translations/{da,el,fr}.lproj/Localizable.strings` | Upstream's version was taken. | The fork has never edited these files. |

## 4. Open questions

None.

## 5. Fork invariants checked

- `project.pbxproj` keeps `DEVELOPMENT_TEAM = S77VC3X88P` and `PRODUCT_BUNDLE_IDENTIFIER = timo.jellyfin.swiftfin`. The merge did not touch the file.
- `TextSubtitleOverlay.swift` caption lift: `progressTopInGlobal` and `controlsBottomInGlobal` (set in iOS `PlaybackControls.swift`) and the `.roles` placement policy are intact.
- `VideoPlayerDimmingOverlay` is still drawn by `MPVVideoPlayerView` and `AetherMediaPlayer`. The container still checks `VideoPlayerDrawsDimmingKey`.
- tvOS `playbackControlsBottomAnchor` is still refreshed in `adjustConstraints`.
- `PlayNextItemObserver`, the "Skip Intro" label and outro Skip suppression in `MediaSegmentObserver`, and the tvOS prompt lift still sit on `VideoPlayerOverlayActionStore`.

## 6. Still to check on a device

- iPad: the status bar now appears while the player controls are visible (#2506). Check that it doesn't overlap the fork's player top bar or the caption lift.
- tvOS: upstream's default focus (#2499) only applies to the shared `ItemView`. Confirm that the fork's `PlatformItemView` and Home focus are unchanged. The tvOS simulator is enough for this.
- Collections and playlists open in server order (#2503). Collections can show TV channels (#2504).
- Episode cards in the shared content-group layout (#2496), wherever the fork still shows them.
- The iPhone simulator can't play video with MPV, so check the caption and dimming behaviour on a real iPhone or the tvOS simulator.

## 7. Next step

Review the `merge/upstream-2026-12-12` branch. When you're happy with it, fast-forward `main` to it and push. This run did not change `main` and did not push.

## Build notes

- The builds ran SwiftFormat and SwiftLint over the tree and changed no files, so no normalization commit was needed.
- Both build logs contain non-fatal `Internal Error: DecodingError.dataCorrupted … Corrupted JSON` lines from a build-phase tool. They didn't stop either build.
- To keep the same device in future runs, update the scheduled task's iOS destination to `platform=iOS Simulator,name=iPhone 17 Pro Max,OS=26.5`, or switch to `name=iPhone 18 Pro Max` (iOS 27.0).
