//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import JellyfinAPI
import SwiftUI

struct PlatformSearchView: View {

    @Default(.Customization.searchPosterType)
    private var searchPosterType

    @Router
    private var router

    @PlayMedia
    private var playMedia

    @State
    private var searchQuery = ""

    @StateObject
    private var viewModel = PlatformSearchViewModel(filterViewModel: .init())
    @State
    private var pendingSeerRequestItem: SeerrClient.MediaResult?

    @ContentBuilder
    private var suggestionsView: some View {
        VStack(spacing: 20) {
            ForEach(viewModel.suggestions) { item in
                Button(item.displayTitle) {
                    searchQuery = item.displayTitle
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
    }

    @ContentBuilder
    private var resultsView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                if let movies = viewModel.unifiedItems[.movie], movies.isNotEmpty {
                    unifiedItemsSection(
                        title: L10n.movies,
                        type: .movie,
                        items: movies,
                        posterType: searchPosterType
                    )
                }

                if let series = viewModel.unifiedItems[.series], series.isNotEmpty {
                    unifiedItemsSection(
                        title: L10n.tvShows,
                        type: .series,
                        items: series,
                        posterType: searchPosterType
                    )
                }

                if let collections = viewModel.items[.boxSet], collections.isNotEmpty {
                    itemsSection(
                        title: L10n.collections,
                        type: .boxSet,
                        items: collections,
                        posterType: searchPosterType
                    )
                }

                if let episodes = viewModel.items[.episode], episodes.isNotEmpty {
                    itemsSection(
                        title: L10n.episodes,
                        type: .episode,
                        items: episodes,
                        posterType: searchPosterType
                    )
                }

                if let musicVideos = viewModel.items[.musicVideo], musicVideos.isNotEmpty {
                    itemsSection(
                        title: L10n.musicVideos,
                        type: .musicVideo,
                        items: musicVideos,
                        posterType: .landscape
                    )
                }

                if let videos = viewModel.items[.video], videos.isNotEmpty {
                    itemsSection(
                        title: L10n.videos,
                        type: .video,
                        items: videos,
                        posterType: .landscape
                    )
                }

                if let programs = viewModel.items[.program], programs.isNotEmpty {
                    itemsSection(
                        title: L10n.programs,
                        type: .program,
                        items: programs,
                        posterType: .landscape
                    )
                }

                if let channels = viewModel.items[.tvChannel], channels.isNotEmpty {
                    circleItemsSection(
                        title: L10n.channels,
                        items: channels
                    )
                }

                if let musicArtists = viewModel.items[.musicArtist], musicArtists.isNotEmpty {
                    itemsSection(
                        title: L10n.artists,
                        type: .musicArtist,
                        items: musicArtists,
                        posterType: .portrait
                    )
                }

                if let people = viewModel.unifiedItems[.person], people.isNotEmpty {
                    circleUnifiedItemsSection(
                        title: L10n.people,
                        items: people
                    )
                }
            }
            .edgePadding(.vertical)
        }
    }

    private func select(_ item: BaseItemDto) {
        switch item.type {
        case .program, .tvChannel:
            guard let userSession = viewModel.userSession, let intent = item.getPlaybackIntent(userSession: userSession) else { return }

            playMedia(intent: intent)

        default:
            router.route(to: .item(item: item))
        }
    }

    private func select(_ item: UnifiedMediaResult) {
        switch item {
        case let .jellyfin(baseItem):
            select(baseItem)
        case let .seerr(seerItem):
            pendingSeerRequestItem = seerItem
        }
    }

    @ContentBuilder
    private func itemsSection(
        title: String,
        type: BaseItemKind,
        items: [BaseItemDto],
        posterType: PosterDisplayType
    ) -> some View {
        PlatformPosterHStack(
            title: title,
            type: posterType,
            items: items,
            action: select
        )
    }

    @ContentBuilder
    private func circleItemsSection(
        title: String,
        items: [BaseItemDto]
    ) -> some View {
        PlatformPosterHStack(
            title: title,
            type: .square,
            items: items
        ) { item in
            CirclePosterButton(
                item: item,
                subtitle: item.number,
                action: {
                    select(item)
                }
            )
        }
        .itemContentAspectRatio(CirclePosterButtonDefaults.rowAspectRatio)
    }

    @ContentBuilder
    private func unifiedItemsSection(
        title: String,
        type: BaseItemKind,
        items: [UnifiedMediaResult],
        posterType: PosterDisplayType
    ) -> some View {
        PlatformPosterHStack(
            title: title,
            type: posterType,
            items: items,
            posterButton: { item in
                PlatformPosterButton(item: item, type: posterType) {
                    select(item)
                } overlay: {
                    UnifiedMediaResultPosterOverlay(item: item)
                }
            }
        )
    }

    @ContentBuilder
    private func circleUnifiedItemsSection(
        title: String,
        items: [UnifiedMediaResult]
    ) -> some View {
        PlatformPosterHStack(
            title: title,
            type: .square,
            items: items
        ) { item in
            CirclePosterButton(
                item: item
            ) {
                select(item)
            }
        }
        .itemContentAspectRatio(CirclePosterButtonDefaults.rowAspectRatio)
    }

    @ContentBuilder
    var body: some View {
        ZStack {
            switch viewModel.state {
            case .error:
                viewModel.error.map {
                    ErrorView(error: $0)
                }

            case .initial:
                if viewModel.hasNoResults {
                    if viewModel.canSearch {
                        ContentUnavailableView.search
                    } else {
                        suggestionsView
                    }
                } else {
                    resultsView
                }

            case .searching:
                ProgressView()
            }
        }
        .animation(.linear(duration: 0.1), value: viewModel.state)
        .ignoresSafeArea(edges: [.bottom, .horizontal])
        .refreshable {
            viewModel.search(query: searchQuery)
        }
        .onFirstAppear {
            viewModel.getSuggestions()
        }
        .onChange(of: searchQuery) { _, newValue in
            viewModel.search(query: newValue)
        }
        .searchable(text: $searchQuery, prompt: L10n.search)
        .fullScreenCover(item: $pendingSeerRequestItem) { item in
            SeerrRequestView(item: item) {
                viewModel.search(query: searchQuery)
            }
        }
    }
}
