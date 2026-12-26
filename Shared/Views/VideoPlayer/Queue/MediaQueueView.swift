//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

@MainActor
struct MediaQueueView: @MainActor VideoPlayerSupplement {

    @Environment(VideoPlayer.ViewState.self)
    private var viewState

    @AdaptiveLayout
    private var viewLayout

    #if os(iOS)
    @State
    private var railSize: CGSize = .zero
    #endif

    let queue: any MediaPlayerQueue
    var displayType: PosterDisplayType = .landscape

    var id: String {
        "Queue-\(ObjectIdentifier(queue))"
    }

    var displayText: Text {
        L10n.queue
    }

    #if os(tvOS)
    /// Matches the series episode rail: the app's poster buttons and overlays,
    /// with the playing item called out in its caption instead of a border.
    @ContentBuilder
    private var cardsView: some View {
        if queue.items.isNotEmpty {
            ScrollViewReader { proxy in
                SeriesEpisodeSelector.EpisodeRow(
                    horizontalPadding: max(viewState.supplementInsets.leading, viewLayout.edgePadding)
                ) {
                    ForEach(queue.items) { entry in
                        QueueCard(entry: entry, isCurrent: entry.id == queue.currentEntryID) {
                            queue.select(entry)
                        }
                        .episodeHStackItemFrame()
                        .id(entry.id)
                    }

                    // Room for the playing item to scroll to the leading edge
                    // even when it is one of the last in the queue.
                    ForEach(0 ..< trailingSpacerCount, id: \.self) { _ in
                        Color.clear
                            .episodeHStackItemFrame()
                            .accessibilityHidden(true)
                    }
                }
                .task(id: scrollRequestID) {
                    // The row lays out lazily, possibly while hidden: wait a frame
                    // so the playing item exists before scrolling to it.
                    await Task.yield()
                    scrollToCurrent(proxy: proxy)
                }
            }
            .focusSection()
            .padding(.vertical, viewLayout.supplementVerticalInset)
        }
    }

    /// Visible columns after the first, matching the episode row's layout.
    private static let trailingColumns = 3

    private var trailingSpacerCount: Int {
        guard let currentEntryID = queue.currentEntryID,
              let index = queue.items.firstIndex(where: { $0.id == currentEntryID })
        else { return 0 }

        let itemsAfterCurrent = queue.items.count - 1 - index
        return max(0, Self.trailingColumns - itemsAfterCurrent)
    }
    #endif

    #if os(iOS)
    /// Card width: portrait shows 1.5 cards like the series page; landscape fits
    /// the card's fixed-height footer into the short supplement area.
    private var cardWidth: CGFloat {
        if viewState.isCompact {
            return EpisodeCardLayout.itemWidth(
                for: railSize.width > 0 ? railSize.width : UIScreen.main.bounds.width,
                columns: 1.5
            )
        }

        // The supplement area runs to the bottom edge; keep the cards clear of it.
        let railHeight = railSize.height - max(viewState.supplementInsets.bottom, viewLayout.edgePadding)
        let fittingWidth = (railHeight - EpisodeCardLayout.footerHeight + EpisodeCardLayout.fadeOverlap)
            * EpisodeCardLayout.artworkAspectRatio
        return max(120, fittingWidth)
    }

    /// The series page's episode cards, with the playing episode labelled
    /// "Now playing" in the accent color, as on tvOS.
    private var cardsView: some View {
        let width = cardWidth

        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: EpisodeCardLayout.itemSpacing) {
                    ForEach(queue.items) { entry in
                        SeriesEpisodeSelector.EpisodeCard(
                            episode: entry.snapshot,
                            action: { _ in queue.select(entry) },
                            isPlaying: entry.id == queue.currentEntryID
                        )
                        .frame(width: width, height: EpisodeCardLayout.height(for: width), alignment: .top)
                        .id(entry.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.leading, max(viewState.supplementInsets.leading, viewLayout.edgePadding), for: .scrollContent)
            .contentMargins(.trailing, max(viewState.supplementInsets.trailing, viewLayout.edgePadding), for: .scrollContent)
            // Otherwise the scroll view takes the full supplement height and centers the rail.
            .frame(height: EpisodeCardLayout.height(for: width))
            .scrollClipDisabled()
            .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
            .task(id: scrollRequestID) {
                await Task.yield()
                scrollToCurrent(proxy: proxy)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { railSize = $0 }
        .padding(.top, viewLayout.edgePadding / 2)
    }
    #endif

    /// Changes whenever the queue is shown or its playing item changes.
    private var scrollRequestID: String {
        let isSelected = viewState.selectedSupplementID == id
        return "\(isSelected)-\(viewState.isCompact)-\(queue.currentEntryID.map { "\($0)" } ?? "")-\(queue.items.count)"
    }

    private func scrollToCurrent(proxy: ScrollViewProxy) {
        guard let currentEntryID = queue.currentEntryID else { return }

        proxy.scrollTo(currentEntryID, anchor: .leading)
    }

    @ContentBuilder
    var body: some View {
        switch queue.state {
        case .content:
            #if os(tvOS)
            cardsView
            #else
            if queue.items.isNotEmpty {
                cardsView
            }
            #endif

        case .initial, .loading:
            EmptyView()

        case .error:
            QueueErrorView(retry: queue.refresh)
        }
    }
}

#if os(tvOS)
private struct QueueCard: View {

    @AppTheme
    private var theme

    let entry: ItemEntry
    let isCurrent: Bool
    let action: () -> Void

    @FocusState
    private var isPosterFocused: Bool

    private var item: BaseItemDto {
        entry.snapshot
    }

    private var caption: String? {
        if isCurrent {
            return L10n.nowPlaying
        }

        return item.episodeLocator?.displayTitle ?? item.subtitle
    }

    @ContentBuilder
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PlatformPosterButton(
                item: item,
                type: .landscape,
                overlayOptions: [.watched, .progress, .unwatched, .durationLeft],
                imageSources: item.type == .episode ? [item.imageSource(.primary, maxWidth: 400)] : nil,
                usesContextMenu: false,
                usesDelayedOverlayFocus: false,
                action: action
            )
            .focused($isPosterFocused)
            .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 4) {
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(isCurrent ? AnyShapeStyle(theme.accentColor) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                        .textCase(.uppercase)
                }

                Text(item.displayTitle)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            // The focused poster grows over its bottom edge; move the labels
            // clear of it, as the series episode cards do.
            .offset(y: isPosterFocused ? 18 : 0)
            .animation(.easeOut(duration: 0.18), value: isPosterFocused)
        }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
#endif
