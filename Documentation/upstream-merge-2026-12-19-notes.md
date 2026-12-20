# Upstream merge 2026-12-19

## 1. Status

| | |
| --- | --- |
| Worktree | `/Users/timohillmann/dev/swiftfin/.claude/worktrees/upstream-merge-2026-12-19` |
| Branch | `merge/upstream-2026-12-19` (based on local `main` at `cb06c99e6`, which equals `origin/main`) |
| Upstream commits merged | 13 (`d3471c502..c662a3526`): 4 feature/fix PRs and 9 Weblate translation commits |
| Merge committed | Yes (`3e6712ef5`): `Merge upstream/main into fork`. Eight files conflicted; all are resolved. |
| iOS simulator build (Xcode 27.3, generic iOS Simulator, Debug) | Succeeded. None of the build's warnings are in the merged or hand-resolved files. |
| tvOS simulator build (Xcode 27.3, generic tvOS Simulator, Debug, `ARCHS=arm64`) | Succeeded, including the Top Shelf extension |

The checkout was clean and local `main` matched `origin/main`. The builds did not reformat any files, so there is no SwiftFormat normalization commit.

The first tvOS build used the generic destination's default architectures. It compiled, but failed to link the x86_64 slice, because the prebuilt `libdovi.a` only contains arm64. The merge didn't cause this, and the 2026-12-14 builds were arm64 only too. Building with `ARCHS=arm64` succeeds. At the end of every run, xcodebuild also printed `Internal Error: DecodingError.dataCorrupted … Corrupted JSON`. It appeared after `** BUILD SUCCEEDED **` and did not affect the result.

## 2. What upstream changed

**Features**
- Manual rotation button in the player (#2520): a new `.rotate` action button (iPhone only), `RotateActionButton.swift`, `UIContainerViewController.rotate()` / `ViewState.rotate()`, and the new string `unableToRotate`. `VideoPlayerActionButton` now conforms to `SupportedCaseIterable` with a per-case `isSupported`. iOS `defaultBarActionButtons` no longer includes `.playbackDestination`.
- Autoplay the next video in folder order (#2434): new `FolderMediaPlayerQueue`. `MediaPlayerManager.play` creates it for `.video` items that have a parent, sorted with that library's saved filters.

**Refactors**
- Player button sizing and animations (#2536): new `VideoPlayerButtonMetrics` (`playerButtonMetrics`) and `VideoPlayerSupplementLayout` (`supplementContentInsets`, `supplementCardInset`, `supplementCardCornerRadius`, `supplementContentSpacing`). `toolbarButtonSize` now comes from the metrics. Supplements get a top padding of `supplementContentSpacing`. The supplement tab buttons use `.regular` control size on large layouts.
- Auto play (#2536): the toggle now goes through `UserSession.isAutoPlayEnabled` / `setAutoPlay(_:)` (debounced, with `UserRecord.pendingAutoPlay`) instead of a `ServerUserAdminViewModel` per button. `ServerUserAdminViewModel.updateConfiguration` uses the new `UserSession.updateUserConfiguration`.
- Toasts (#2536): `PlaybackControls` reads the toast through `@Toaster` (an `@EnvironmentObject`). The container injects `viewState.toastProxy` on iOS.

**tvOS fixes**
- Item view stutter on focus changes (#2531): shared `ContentGroupScrollView` and `ItemView` only.
- On tvOS the Info supplement poster is clipped with `supplementCardContentCornerRadius` (#2536).

**Player fixes**
- Supplement presentation: `supplementHeight` is set and laid out before the offset animation, so the panel no longer resizes during the slide (#2536).
- Queue error view and playback buttons restyled with the new metrics (#2536).

**Translations**
- Weblate updates for Arabic, Bulgarian, Catalan, Dutch, French, Lithuanian and Polish. These merged as upstream's files, because the fork has not changed them.

## 3. Resolved conflicts

| File | Resolution | Why |
| --- | --- | --- |
| `Shared/Objects/MediaPlayerManager/MediaPlayerManager.swift` | Took upstream's folder queue, inside the fork's `offlineRecordID == nil` guard. | Downloads play without a server. `FolderMediaPlayerQueue` loads siblings from the server just like the episode queue, so it gets the same guard. |
| `Shared/Objects/VideoPlayerActionButton.swift` | Kept the fork's `play.square.stack` secondary icon for `.autoPlay`. Took everything else from upstream (`.rotate`, `isSupported`, `UIDevice.supportsLiquidGlass`). | The fork chose a queue icon on purpose, so auto play doesn't read as a second play button. |
| `.../ActionButtons/AutoPlayActionButton.swift` | Took upstream's `UserSession`-based toggle and localized "On"/"Off" toast. The toast icon uses `VideoPlayerActionButton.autoPlay.systemImage` / `secondarySystemImage`, as in the fork, instead of upstream's hard-coded `play.circle.fill` / `stop.circle`. | Upstream's logic is better (debounced, no per-button view model). The fork's icons stay consistent. |
| `Shared/Views/VideoPlayer/Components/PosterCollectionView.swift` | Kept the fork's `ScrollViewReader` + `LazyVStack` that scrolls to the current item. Its horizontal margins now come from upstream's `supplementContentInsets` instead of the removed row insets plus padding. The top and bottom margins add the 8pt that upstream removed from the poster, so the first row lines up where it did before. | Upstream moved the row insets from `ListRow` onto the collection (`CollectionVGrid`). Without this change, rows would touch the screen edges in the fork's list. |
| `Shared/Views/VideoPlayer/Components/VideoPlayer+OverlayActions.swift` | Kept the fork's `overlayActionButtonStyle()` (tab-button style on tvOS, `.capsule` on iOS). Dropped upstream's `playerButtonMetrics` padding, font and frame on the label, and the unused `viewLayout`. | Upstream's label padding was made for its white capsule style. With the fork's style it would pad the button twice. |
| `Swiftfin/Views/VideoPlayer/PlaybackControls/PlaybackControls.swift` | Took upstream's `@Toaster` toast block. Kept the fork's `controlsBottomInGlobal` geometry tracking. Removed the fork's `ToastSlot` workaround. | `ToastSlot` existed because `PlaybackControls` didn't observe `ToastProxy`, so timed dismissals didn't redraw. `@Toaster` is an `@EnvironmentObject`, which does observe it, and `ToastProxy` animates with `withAnimation`. That fixes the same bug at its source. |
| `Shared/Objects/MediaPlayerManager/Supplements/MediaInfoSupplement.swift` (4 hunks) | Metadata row: took upstream's flattened `DotHStack` and kept the fork's `!showsLocatorCaption` check. Row layout: kept the fork's large-layout `.center` alignment, with upstream's `supplementCardInset` spacing. Text stack: kept the fork's locator caption, with upstream's `textSpacing`. Large view: kept the fork's glass `panelBackground` panel instead of upstream's `.thinMaterial` card. | Keeps the fork's large-layout panel and caption (same as last week). Takes upstream's spacing everywhere else. |
| `Translations/en.lproj/Localizable.strings` | Merged as UTF-8 text, then written back as UTF-16 LE with a BOM. The only change is the new `unableToRotate` key. | Git treats this file as binary. Round-tripping the encoding was checked to be byte-exact. |

The other files that both sides changed merged without conflicts. I read upstream's part of each of them: `AdaptiveLayout`, `NavigationRoute+Settings`, `UserSession+Users`, `VideoPlayer+ActionButtons`, `VideoPlayer+Toolbar`, `VideoPlayer+Container`, `VideoPlayer+Supplements`, `VideoPlayer+ViewState` and `project.pbxproj`. None of them break fork code. The fork's `VideoPlayerSettingsView` still writes `enableNextEpisodeAutoPlay` through `ServerUserAdminViewModel`, and that still works.

Fork invariants after the merge: the signing team `S77VC3X88P` and bundle ID `timo.jellyfin.swiftfin` in `project.pbxproj` are unchanged. The only new pbxproj line is upstream's tvOS exclusion for `RotateActionButton.swift`.

## 4. Open questions

No merge conflicts are left open. Two follow-ups need the owner's decision. Neither blocks the merge.

### Does upstream's new supplement top padding double the fork's gaps?

- **Files:** `Shared/Views/VideoPlayer/Container/VideoPlayer+Supplements.swift` (upstream), `MediaInfoSupplement.largeView`, `MediaQueueView` and `PosterCollectionView` (fork).
- **Upstream (#2536):** every supplement now gets `.padding(.top, viewLayout.supplementContentSpacing)`.
- **Fork:** the large Info panel and the queue already add their own `supplementVerticalInset`, and the compact list adds a top content margin.
- **Clash:** possibly a larger gap between the tab buttons and the panel or list on iPad and tvOS. This can only be judged on screen.
- **Options:** 1. Leave it as it is if it looks right. 2. Remove the fork's own top inset from those three views. *(Recommended if the gap looks doubled. It keeps upstream's single spacing value.)*

### Last week's question is still open: rich-text overviews in the fork's item views

Nothing changed here. See `upstream-merge-2026-12-14-notes.md`, section 4.

## 5. Check before merging to `main`

- Both simulator builds pass (section 1), but nothing has been run in a simulator or on a device yet.
- Auto play toggle: the icon switches between `play.square.stack.fill` and `play.square.stack`. The toast shows localized "Auto play On/Off" and disappears on its own (this checks that removing `ToastSlot` is safe).
- Next-episode and "Up next" prompts: they still use the fork's tab-button style. Their padding should not look doubled.
- Queue supplement on iPhone: it opens scrolled to the current item, and rows are inset from the screen edges.
- Info supplement, large layout (iPad and tvOS): the glass panel, the locator caption, and the gap below the tab buttons (see section 4).
- New rotate button (iPhone): it's not in the default bar, so add it through Settings. Rotating works, or an error toast appears.
- Folder autoplay: play a home video inside a folder. The next video starts when it ends. Playing a downloaded video does not try to load a folder queue.

## 6. Next step

Review the `merge/upstream-2026-12-19` branch on a device or simulator. If you're happy with it, fast-forward `main` to it and push. That wasn't done here.
