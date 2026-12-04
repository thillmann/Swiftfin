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

    #if os(tvOS)
    @AdaptiveLayout
    private var viewLayout
    #endif

    let queue: any MediaPlayerQueue
    var displayType: PosterDisplayType = .landscape

    var id: String {
        "Queue-\(ObjectIdentifier(queue))"
    }

    var displayTitle: String {
        L10n.queue
    }

    @ViewBuilder
    private var itemsView: some View {
        if queue.items.isNotEmpty {
            VideoPlayer.PosterCollectionView(
                data: queue.items,
                currentElementID: queue.currentEntryID,
                isCompact: viewState.isCompact,
                displayType: displayType,
                action: queue.select
            ) { item in
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.displayTitle)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    DotHStack {
                        if let subtitle = item.subtitle {
                            Text(subtitle)
                        }

                        if let runtime = item.snapshot.runTimeLabel {
                            Text(runtime)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    #if os(tvOS)
    /// Matches the series episode rail: the app's poster buttons and overlays,
    /// with the playing item called out in its caption instead of a border.
    @ViewBuilder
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
                }
                .onAppear {
                    scrollToCurrent(proxy: proxy)
                }
                .onChange(of: queue.currentEntryID) {
                    scrollToCurrent(proxy: proxy)
                }
            }
            .focusSection()
            .padding(.vertical, viewLayout.edgePadding)
        }
    }

    private func scrollToCurrent(proxy: ScrollViewProxy) {
        guard let currentEntryID = queue.currentEntryID else { return }

        proxy.scrollTo(currentEntryID, anchor: .leading)
    }
    #endif

    var body: some View {
        switch queue.state {
        case .content:
            #if os(tvOS)
            cardsView
            #else
            itemsView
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

    let entry: ItemEntry
    let isCurrent: Bool
    let action: () -> Void

    private var item: BaseItemDto {
        entry.snapshot
    }

    private var caption: String? {
        if isCurrent {
            return L10n.nowPlaying
        }

        return item.episodeLocator ?? item.subtitle
    }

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
            .padding(.bottom, 8)

            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .textCase(.uppercase)
            }

            Text(item.displayTitle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
#endif
