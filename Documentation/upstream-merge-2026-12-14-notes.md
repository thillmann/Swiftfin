# Upstream merge 2026-12-14

## 1. Status

| | |
| --- | --- |
| Worktree | `/Users/timohillmann/dev/swiftfin/.claude/worktrees/upstream-merge-2026-12-14` |
| Branch | `merge/upstream-2026-12-14` (based on local `main` at `e9d8633aa`, which equals `origin/main`) |
| Upstream commits merged | 3 (`97aca4cb2..d3471c502`, up to tag `1.7.2`) |
| Merge committed | Yes (`2fd577b5e`): `Merge upstream/main into fork`. Two files conflicted; both were resolved by keeping both sides. |
| iOS simulator build (iPhone 17 Pro Max, iOS 26.5) | Succeeded |
| tvOS simulator build (Apple TV 4K 3rd gen, arm64) | Succeeded (the asset catalog step took about 30 minutes; nothing failed) |

The checkout was clean and local `main` matched `origin/main`. The simulator builds did not reformat any files, so there is no SwiftFormat normalization commit.

## 2. What upstream changed

**Features**
- Markdown and HTML parsing for overviews and the login disclaimer (#2475). This adds `Shared/Objects/RichText/` (`RichText`, `HTMLTextParser`, `HTMLTag`). `ItemRecord` and `ItemEntry` expose `overview` / `currentProgramOverview` as `RichText?` through `$item`, and `ItemRecord` now stores a live item's `currentProgram` as its own record. `BaseItemDto.firstTagline` skips blank taglines. On tvOS, the shared `ItemOverviewView` becomes focusable and the Siri Remote can scroll it.
- Collections in the shared item view (#2522): a new `ItemCollectionsLibrary`, and a matching `ItemContentGroupProvider` entry.
- Season rows in Collections (#2523): `BaseItemDto+LibraryParent` no longer groups box sets.

**Refactors**
- `UserSignInViewModel.serverDisclaimer` is now an `AttributedString` (part of #2475).

**tvOS fixes**
- The overview scroll and focus change in #2475 (shared `ItemOverviewView` only).

**Player fixes**
- None. `MediaInfoSupplement` only switched to the rich-text overview (#2475).

**Translations**
- None.

## 3. Auto-resolved files

| File | Resolution | Why |
| --- | --- | --- |
| `Shared/Objects/MediaPlayerManager/Supplements/MediaInfoSupplement.swift` | Kept both: the fork's `showsLocatorCaption` and upstream's `overview` computed property (plain text from `RichText`). | The two sides added different computed properties at the same spot. Neither one changes the other. The fork's large-layout panel, glass background and locator caption are unchanged. |
| `Shared/Views/MediaInformation/ItemOverview.swift` | Kept the fork's bold `S1E2: ` prefix and joined it to upstream's rich text: `Text(prefix).fontWeight(.bold) + Text(overview.attributedString)`. Upstream's `firstTagline`, tvOS focus and Siri Remote panning were taken as they are. | The fork added an episode-label prefix (`2f443fac0` era). Upstream switched the body to an `AttributedString`. Both behaviours are kept. |

Everything else merged without conflicts. No fork-only code used the changed APIs (`serverDisclaimer`, the removed `ItemRecord.withoutPlaylistOccurrences`, the `currentProgram` access level), so none of it needed an update.

Fork invariants were checked after the merge and still hold: signing team and bundle ID in `project.pbxproj`, the caption lift and `.roles` placement policy, the dimming overlay drawn by MPV and Aether, the tvOS `playbackControlsBottomAnchor` refresh, and the player prompts on `VideoPlayerOverlayActionStore`. Upstream touched none of those files.

## 4. Open questions

No merge conflicts are left open. One follow-up needs the owner's decision, and it doesn't block this merge:

### Should the fork's own item views use upstream's rich-text overviews?

- **Files:** fork-only overview views, including `Swiftfin/Views/ItemView/Components/OverviewView.swift`, `AboutView/Components/OverviewCard.swift`, `ScrollViews/CinematicScrollView.swift`, `CompactLogoScrollView.swift`, `iPadOSCinematicScrollView.swift`, `SimpleScrollView.swift`, `EpisodeSelector/Components/EpisodeCard.swift`; and on tvOS `Views/ItemView/Components/OverviewView.swift`, `AboutView/Components/OverviewCard.swift`, `EpisodeSelector/EpisodeSelector.swift`, plus the Top Shelf summary in `Services/TopShelfResumeCacheWriter.swift`.
- **Fork:** these platform views (from `09f21c92e`) show `item.overview` as a raw `String`.
- **Upstream (#2475):** overviews that contain HTML or Markdown now render properly in the shared views, through `RichText`. Upstream's shared views and the player info panel now strip markup; the fork's views still don't.
- **Clash:** none in the code. It all compiles. But an overview with `<i>…</i>` or `**bold**` shows its raw tags in the fork's detail pages, and shows them cleanly in the player and the shared overview sheet.
- **Options:**
  1. Switch the fork views to `RichText(item.overview)`: `.attributedString` where the text has room, `.plainText` where it's clamped to a few lines, and for Top Shelf. *(Recommended. It's a small, mechanical change, and the layout stays the same.)*
  2. Use `.plainText` everywhere, which strips markup without styling it.
  3. Leave it as it is.

## 5. Check on a device

- An overview that contains HTML or Markdown, in the player Info panel (iOS and tvOS) and in the "Overview" sheet. On iOS the sheet should show the bold `S1E2:` prefix followed by the styled text.
- tvOS: the shared overview sheet is now focusable, and the Siri Remote can scroll it. Make sure this doesn't trap focus when it's opened from the fork's item pages.
- Collections: the new Collections row and the season rows inside box sets, wherever the fork routes to the shared item view.
- The login disclaimer on the sign-in screen (now `AttributedString`).
- No player code changed, so a quick playback check on the tvOS simulator is enough. The iPhone simulator can't play video with MPV.

## 6. Next step

Review the `merge/upstream-2026-12-14` branch. If you're happy with it, fast-forward `main` to it and push. That wasn't done here.
