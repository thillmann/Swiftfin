# Upstream merge 2026-12-24

## 1. Status

| | |
| --- | --- |
| Worktree | `/Users/timohillmann/dev/swiftfin/.claude/worktrees/upstream-merge-2026-12-24` |
| Branch | `merge/upstream-2026-12-24` (based on local `main` at `5f912cbd5`, which equals `origin/main`) |
| Upstream commits merged | 11 (`c662a3526..51f9ff9ea`): 5 feature/refactor/fix PRs and 6 Weblate translation commits |
| Merge committed | Yes: `Merge upstream/main into fork`, followed by 4 fix commits and this notes commit. 12 files conflicted; all are resolved. |
| iOS simulator build (Xcode 27.3, iPhone 17 Pro Max, iOS 26.5, Debug) | Succeeded |
| tvOS simulator build (Xcode 27.3, Apple TV 4K (3rd generation), Debug, `ARCHS=arm64`) | Succeeded, including the Top Shelf extension |

The checkout was clean (apart from the untracked `.claude/` folder) and local `main` matched `origin/main`. The builds' SwiftFormat phase changed nothing outside the files I edited, so there is no separate SwiftFormat normalization commit. `swiftformat --lint` (0.64.7) found no parse errors in any changed Swift file.

This merge was much larger than usual. Two upstream refactors (#2538 and #2548) changed APIs across ~470 files, and the fork's own code used many of the old APIs. The conflicts themselves were small. Most of the work was in the build fixes (section 3b).

Commits on the branch, after `main`:

| Commit | Purpose |
| --- | --- |
| `d6525e0d1` | Merge upstream/main into fork (conflict resolutions only) |
| `b40ca9849` | Keep fork view models as `ObservableObject` after upstream's Observable migration |
| `51ee0527a` | Observe upstream's migrated view models with Observation in fork views |
| `7114053f9` | Import Defaults in StoredValues+User |
| `def602374` | Adapt fork code to upstream's `Displayable.displayText` API |

The branch builds only at its tip; the intermediate commits do not build on their own.

## 2. What upstream changed

**Features**
- Opt-in "Start in Landscape" setting (#2535): new `Defaults[.VideoPlayer.startInLandscape]`, a toggle in `VideoPlayerSettingsView`, and `UIContainerViewController.rotateToLandscapeIfNeeded()`, called once the player first appears (iPhone only, not for remote playback). `rotate()` was split into `rotate(to:)`. New string `startInLandscape`.

**Refactors**
- Accessible Format Styles (#2538, 406 files): `Displayable` now has only `@TextBuilder var displayText: Text`; `displayTitle: String` is gone from the protocol (many types still have it as a plain property). New `TextBuilder`, `EpisodeLocator` and `EpisodeLocatorFormatStyle`, plus spoken format styles for bitrate, aspect ratio, pixel dimensions, program time ranges, playback speed and position. `BaseItemDto.episodeLocator` / `seasonEpisodeLocator` now return `EpisodeLocator?`, `parentTitle` / `parentLabel` return `Text?`, and `runTimeLabel`, `progressLabel`, `seasonEpisodeLabel`, `playButtonLabel` and `playButtonAccessibilityValue` were removed (replaced by `runtime` / `progressDuration` with format styles). `BaseItemKind.pluralDisplayTitle` became `pluralDisplayText`. `TitledLibraryParent` stores `displayText` and `pagingLibraryID`, and `LibraryParent` now requires `pagingLibraryID`. `PosterAccessibility` builds `Text` labels. `ListRowMenu` (tvOS), `Label`, `Menu`, `Picker`, `Section` and `LabeledContent` gained `some Displayable` initializers.
- Observable migration (#2548, 118 files): the base `ViewModel` is now `@Observable` (no longer `ObservableObject`), and upstream's view models, `MediaSession`, `MediaPlayerManager`, the players and queues moved from `@Stateful`/`@Published` to `@StatefulObservable`/Observation. Views hold them with `@State` or plain properties and show errors with `.errorAlert(viewModel.events)` instead of `.errorMessage($viewModel.error)`. `ItemEditorViewModel.Event` gained an `.error` case.
- Toolbar profile image content margins (#2541): on iOS 27 the first tab's settings button uses `ToolbarItem(...).contentMarginsRemoved()` and a 40×40 profile image.

**tvOS fixes**
- Scrubbing ignores rate changes for Live TV (part of #2549).

**Player fixes**
- Live TV always plays at normal speed (#2549): `MediaSession.effectiveRate` returns 1 for live streams; AVPlayer and MPV start at `effectiveRate`; the iPad keyboard speed shortcuts are ignored for live streams. Aether already takes its rate from `MediaSession.effectiveRate`, so it is covered too.

**Translations**
- 6 Weblate commits: Catalan (2), Czech, Chinese (Simplified), Lithuanian, Polish. Only `en.lproj` conflicted (see below); the rest merged as upstream's files.

## 3. Resolved conflicts

### 3a. Conflicted files

| File | Resolution | Why |
| --- | --- | --- |
| `Translations/en.lproj/Localizable.strings` | Three-way union by key (UTF-16 kept, sorted as before). Adds upstream's 8 new keys; the fork's 138 extra keys are kept; no key had different edits on both sides. | Translations: union by key |
| `Shared/Strings/Strings.swift` | Kept both `normal` (fork) and upstream's new `normalPlaybackSpeed` | Union by key |
| `Shared/Errors/NetworkError.swift` | Fork side (`import Foundation`) | The fork replaced the file with `NetworkFailure`; upstream only swapped an import in the old commented-out code |
| `Swiftfin/Components/SettingsBarButton.swift` | Fork side | The fork rewrote the button (server/user, appearance) and places it in `HomeView`; upstream's #2541 change targets its own `FirstTabSettingsBarButton`, which the fork doesn't use. See judgment call 1. |
| `Shared/Coordinators/Tabs/MainTabView.swift` | Fork side; `Label(tab.item.title, …)` → `Label(tab.item, …)` | Fork tab layout and native search tab kept; upstream's toolbar settings button is not used by the fork |
| `Shared/Coordinators/Tabs/TabItem.swift` | Upstream's `displayText: Text` storage and `title: some Displayable` init; fork's `labelStyle` and tab definitions kept; the fork's `title`/`displayTitle` String properties removed | API rename carried over; the only reader of `title` was `MainTabView` |
| `Shared/Objects/UnplayedIndicatorType.swift` | Upstream's `displayText`; fork's `Identifiable`/`id` and `import Defaults` kept | API rename carried over |
| `Swiftfin tvOS/Components/ListRowMenu.swift` | Upstream's `some Displayable` initializers; the fork's card-style body kept unchanged | The new initializers cover the fork's String/Text overloads; the fork's `Text(option.displayTitle)` picker no longer compiled |
| `Shared/Objects/MediaPlayerManager/Supplements/MediaInfoSupplement.swift` | Fork's large-layout locator caption kept, using `seasonEpisodeLocator` / `episodeLocator` `.displayText` | Fork layout kept; upstream API rename carried over |
| `Shared/Views/VideoPlayer/Components/Toolbar/ActionButtons/PlaybackSettingsActionButton.swift` | Fork side (`versionMenuTitle`, `versionSummary ?? versionTitle`) | Fork's multi-version menu labels kept; those helpers still exist |
| `Shared/Views/VideoPlayer/Components/Toolbar/VideoPlayer+Toolbar.swift` | Fork's live badge and "S1E2 • Title" subtitle kept; title is now upstream's `Text` (`parentTitle` / `displayText`) | Fork layout kept; upstream API rename carried over |
| `Shared/Views/VideoPlayer/Queue/MediaQueueView.swift` | Fork side (episode-card queue on iOS, poster rail on tvOS) | The fork replaced upstream's `PosterCollectionView` queue; upstream only renamed APIs inside it |

### 3b. Build fixes after the merge

Most fork screens are built on fork-only view models and String labels. I kept their behaviour rather than migrating them to upstream's new style:

| Change | Files | Why |
| --- | --- | --- |
| Fork view models declare `ObservableObject` | `HomeViewModel`, `ProgramsViewModel`, `DownloadListViewModel`, `PlatformSearchViewModel`, `MediaViewModel`, `ItemTypeCollection`, `ItemViewModel` (and subclasses), `PlatformPagingLibraryViewModel` (and subclasses), tvOS `TrendingViewModel`, `BrowseByOptionViewModel`, `BrowseBySectionViewModel`, `GenreLibraryViewModel` | Upstream's `ViewModel` is no longer an `ObservableObject`. These keep `@Published` and Combine publishers, so the home, item, library, search and downloads screens observe and invalidate exactly as before. See judgment call 2. |
| `@State` + `.errorAlert(viewModel.events)` for upstream's migrated models | `ItemEditorMenu`, `PlatformItemView.ItemManagementButtons`, `PlatformCustomizeSettingsView`, iOS `LibraryGenreFilterButton` | `ItemEditorViewModel`, `ServerUserAdminViewModel` and `FilterViewModel` are `@Observable` now; same pattern as upstream's own views |
| String labels restored | New `BaseItemDto+ForkLabels.swift` (`seasonEpisodeLabel`, `runTimeLabel`, `progressLabel`: the previous implementations, plus `parentTitleLabel`); new `BaseItemKind+ForkLabels.swift` (`pluralDisplayTitle`) | Fork heroes, poster overlays, library rows, downloads and item scroll views build labels from Strings |
| `PlatformPoster` requires `displayTitle: String` | `PlatformPoster`, `ChapterInfo.FullInfo`, `BaseItemPerson` (its `displayTitle` changed from `private` to internal) | The fork's poster buttons use String titles, initials and labels |
| `displayText` added next to `displayTitle` | `PlatformItemViewType`, `UnifiedMediaResult`, `MediaViewModel.MediaType`, `ChannelProgram`, `PlatformAnyPoster`, tvOS circle posters | `Displayable` conformance |
| `PlatformTitledLibraryParent` + `platformDisplayTitle` | New `PlatformTitledLibraryParent.swift`; Next Up, Recently Added and paging library view models; both platforms' paging library and "Latest in" views | The fork's libraries need String navigation/row titles; upstream's `TitledLibraryParent` stores only `Text` |
| `EpisodeLocator.displayTitle` at String call sites | iOS `EpisodeCard`, tvOS `EpisodeSelector`, tvOS `QueueCard` | `episodeLocator` is no longer a String. It renders the same "Episode N" text. |
| Text-based accessibility labels | Both `PlatformPosterButton`s | `PosterAccessibility.label` is now a view of `Text`s |
| `displayText` instead of `displayTitle` | tvOS supplement tab buttons, iOS channel layout menu label, `PillHStack` | No String title available any more; same visible text |
| `import Defaults` | `StoredValues+User.swift` | Upstream removed the import from `BaseItemDto.swift` |
| `.error` event case handled | `PlatformItemView.ItemManagementButtons` | New `ItemEditorViewModel.Event.error` case |

### Fork invariants checked

- `project.pbxproj` still has `DEVELOPMENT_TEAM = S77VC3X88P` and `PRODUCT_BUNDLE_IDENTIFIER = timo.jellyfin.swiftfin`; upstream didn't touch the project file or `Package.resolved`.
- Captions: `TextSubtitleOverlay.swift` is unchanged (tvOS fractions, iOS `progressTopInGlobal`/`controlsBottomInGlobal`, `.roles` placement policy while lifting). `PlaybackControls.swift` only lost an unused `import Defaults` upstream.
- Dimming: `VideoPlayerDimmingOverlay` is still drawn by `MPVVideoPlayerView` and `AetherMediaPlayer`; the container still checks `VideoPlayerDrawsDimmingKey`.
- tvOS: `playbackControlsBottomAnchor` is still refreshed in `adjustConstraints`.
- Player prompts: `PlayNextItemObserver`, the Skip Intro label, outro Skip suppression and the tvOS prompt lift are unchanged on top of `VideoPlayerOverlayActionStore`.

## 4. Open questions

None. Nothing was left conflicted. A few judgment calls are worth a look:

1. **#2541 toolbar settings button on iOS 27.** Upstream removes the toolbar content margins and sizes the profile image to 40×40 on iOS 27. The fork's own `SettingsBarButton` (44 pt circle, placed in `HomeView`) doesn't get this. If the fork's button looks inset or clipped in the iOS 27 toolbar, add `.contentMarginsRemoved()` to its `ToolbarItem` in `Swiftfin/Views/HomeView/HomeView.swift`.
2. **`ObservableObject` on fork view models.** This is the lowest-risk way to keep the fork's screens behaving exactly as before. The alternative is to migrate them to `@Observable`/`@StatefulObservable` as upstream did: finer-grained invalidation, but it touches every fork screen, the Combine-based update paths and the home backdrop's deliberately narrow updates. Worth doing as its own change later, not in a merge.
3. **String labels vs upstream's accessible format styles.** Fork screens keep their previous String labels, so they don't get upstream's improved VoiceOver phrasing (for example spoken "Season 1, Episode 2" and spoken runtimes). Upstream's shared views do. Migrating fork labels to `EpisodeLocator`/`Text(runtime, format: …)` is a possible follow-up.
4. **Start in Landscape (#2535)** merged as-is. The fork keeps iPhone UI portrait-only outside the player and adds its own rotate button; the new setting rotates once on player appear. It should be compatible, but needs a device check.

Pre-existing, not from this merge: both builds warn that `TabItem`'s `Hashable`/`Equatable` conformance crosses into main-actor code. The fork's `TabItem` drops upstream's `@MainActor Identifiable, @MainActor Hashable` annotations, as it did on `main`.

## Test results (2026-12-24)

| Suite | Result |
| --- | --- |
| `SwiftfinMacros` unit tests (`swift test`) | 18/18 passed |
| iOS smoke tests (Swiftfin Smoke iPhone 17 Pro Max, iOS 26.5, fresh install) | 8/8 passed |
| tvOS smoke tests (Swiftfin Smoke Apple TV 4K, tvOS 27.0, fresh install) | 7/7 passed |

Three problems came up before these runs, and none were app bugs:

- **Stale test session (401s).** Both smoke simulators still had the demo session from the 2026-12-12 run, and the demo server no longer accepts that token. `test01` passed by reusing it, then every content test failed. Before a smoke run, delete the app (`xcrun simctl uninstall <sim> org.jellyfin.swiftfin`) or recreate the simulators.
- **tvOS `test02_HomeLoads` heading check.** Home loads in under 10 s. But on tvOS the Next Up row hides when empty, and the demo user's shared watch history currently has no Next Up items. The resume hero is followed directly by "Recently Added", and the "Latest in" rows are further down a lazy stack, so they aren't in the accessibility tree. The test only accepted "Latest", "Next Up" or "Continue", so it also failed on unmodified `main` today. It now also accepts "Recently Added" (case-insensitive).
- **tvOS `test06_Playback` clock parsing (caused by this merge).** Upstream #2538 renders `Text(_, format: .runtime)` with a spoken accessibility label ("1 minute, 5 seconds"), so the test's `H:MM:SS` parser read 0 for every sample even though video was playing. The test now checks that the elapsed-time label changes.

## 5. Still to check on a device

The iPhone simulator can't play video with MPV; the tvOS simulator can.

- Home, item, library, search, Seerr browse and downloads screens on both platforms: content loads and updates after refresh, played/favourite changes, deletion and returning from playback. The view models are now `ObservableObject` subclasses of an `@Observable` base.
- Item editor menu, refresh metadata, delete item and customize settings (hide played in latest / missing episodes): actions still work and error alerts appear.
- Labels: poster season/episode overlays, runtimes and time left, "Latest in …" row titles, Next Up / Recently Added titles, collection section titles, iOS genre filter badge, tvOS supplement tab titles, tvOS episode and queue captions.
- Player: Info panel locator caption (large layout), toolbar title with "S1E2 • Title" and the Live badge, version/bitrate menus, Live TV plays at 1× (all three players, including Aether), and the captions/dimming/prompt behaviour above.
- iPhone: "Start in Landscape" on and off, together with the fork's rotate button.
- VoiceOver on poster buttons (labels are now built from `Text`).

## 6. Next step for the owner

Review the branch (`git log main..merge/upstream-2026-12-24`), then fast-forward `main` to it and push when happy:

```sh
git -C /Users/timohillmann/dev/swiftfin merge --ff-only merge/upstream-2026-12-24
git -C /Users/timohillmann/dev/swiftfin push origin main
```

Remove the worktree afterwards with `git worktree remove .claude/worktrees/upstream-merge-2026-12-24`.
