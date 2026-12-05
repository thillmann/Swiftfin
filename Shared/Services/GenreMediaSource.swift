//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI

@MainActor
final class GenreMediaSource {

    private let genre: MediaGenre
    private let itemTypes: [BaseItemKind]
    private let pageSize: Int
    private let maxSeerrPagesPerLoad: Int
    private let viewModel: ViewModel

    private var nextSeerrPage = 1
    private(set) var hasNextAvailablePage = true
    private var isLoadingNextAvailablePage = false
    private var librarySignatures = Set<String>()
    private var availableIDs = Set<String>()

    init(
        genre: MediaGenre,
        itemTypes: [BaseItemKind] = [.movie, .series],
        pageSize: Int = 20,
        maxSeerrPagesPerLoad: Int = 3,
        viewModel: ViewModel
    ) {
        self.genre = genre
        self.itemTypes = itemTypes
        self.pageSize = pageSize
        self.maxSeerrPagesPerLoad = maxSeerrPagesPerLoad
        self.viewModel = viewModel
    }

    func reset() {
        nextSeerrPage = 1
        hasNextAvailablePage = true
        isLoadingNextAvailablePage = false
        librarySignatures = []
        availableIDs = []
    }

    func loadAllInLibraryItems() async throws -> [UnifiedMediaResult] {
        let fetchedItems = try await fetchAllJellyfinItems()
        librarySignatures = Set(fetchedItems.map { item in
            SeerrLibraryMatcher.mediaSignature(for: item)
        })

        return deduplicatedJellyfinItems(fetchedItems).map(UnifiedMediaResult.jellyfin)
    }

    func loadNextAvailablePage() async -> [UnifiedMediaResult] {
        guard hasNextAvailablePage, !isLoadingNextAvailablePage else { return [] }
        guard SeerrIntegration.isAvailable else {
            hasNextAvailablePage = false
            return []
        }
        guard genre.seerrMovieGenreIDs.isNotEmpty || genre.seerrTVGenreIDs.isNotEmpty else {
            hasNextAvailablePage = false
            return []
        }

        isLoadingNextAvailablePage = true
        defer {
            isLoadingNextAvailablePage = false
        }

        var appendedItems: [SeerrClient.MediaResult] = []

        for _ in 0 ..< maxSeerrPagesPerLoad {
            let page = nextSeerrPage
            let seerrPage = await getSeerrItems(page: page)

            nextSeerrPage += 1
            hasNextAvailablePage = seerrPage.hasNextPage

            guard seerrPage.items.isNotEmpty else { break }

            let availableSeerrItems = await availableSeerrItems(from: seerrPage.items)
            appendedItems.append(contentsOf: availableSeerrItems)

            if appendedItems.count >= pageSize || !hasNextAvailablePage {
                break
            }
        }

        return appendedItems.map(UnifiedMediaResult.seerr)
    }

    /// All library items in the genre.
    ///
    /// Jellyfin ignores a genre filter it doesn't know and returns the whole library
    /// (asking for the "Animated" alias paged through every series), so only the
    /// aliases the server actually has are queried, and each item's genres are
    /// checked as well.
    private func fetchAllJellyfinItems() async throws -> [BaseItemDto] {
        let wantedNames = Set(genre.jellyfinGenres.map { $0.value.lowercased() })

        var genresParameters = Paths.GetGenresParameters()
        genresParameters.includeItemTypes = itemTypes
        genresParameters.enableImages = false
        let serverGenres = try await viewModel.send(Paths.getGenres(parameters: genresParameters)).value.items ?? []
        let genreNames = serverGenres
            .compactMap(\.name)
            .filter { wantedNames.contains($0.lowercased()) }

        var fetchedItems: [BaseItemDto] = []

        for genreName in genreNames {
            var startIndex = 0

            while true {
                try Task.checkCancellation()

                var parameters = Paths.GetItemsParameters()
                parameters.enableUserData = true
                parameters.fields = .MinimumFields + [.genres]
                parameters.genres = [genreName]
                parameters.includeItemTypes = itemTypes
                parameters.isRecursive = true
                parameters.limit = 100
                parameters.sortBy = [ItemSortBy.premiereDate]
                parameters.sortOrder = [.descending]
                parameters.startIndex = startIndex

                let items = try await viewModel.send(Paths.getItems(parameters: parameters)).value.items ?? []
                startIndex += items.count

                fetchedItems += items.filter { item in
                    (item.genres ?? []).contains { wantedNames.contains($0.lowercased()) }
                }

                guard items.count >= 100 else { break }
            }
        }

        // Newest release first; the aliases are fetched separately, so sort the merged list.
        return fetchedItems.sorted { ($0.premiereDate ?? .distantPast) > ($1.premiereDate ?? .distantPast) }
    }

    private func availableSeerrItems(from items: [SeerrClient.MediaResult]) async -> [SeerrClient.MediaResult] {
        var results: [SeerrClient.MediaResult] = []

        for item in items {
            let signature = SeerrLibraryMatcher.mediaSignature(for: item)
            guard !librarySignatures.contains(signature) else { continue }
            guard availableIDs.contains(SeerrLibraryMatcher.key(for: item)) == false else { continue }
            guard await libraryMatch(for: item) == nil else {
                librarySignatures.insert(signature)
                continue
            }

            results.append(item)
            availableIDs.insert(SeerrLibraryMatcher.key(for: item))
        }

        return results
    }

    private func getSeerrItems(page: Int) async -> (items: [SeerrClient.MediaResult], hasNextPage: Bool) {
        // Newest releases first, capped at today so unreleased titles don't fill the first pages.
        let today = Self.releaseDateFormatter.string(from: .now)

        var results: [SeerrClient.MediaResult] = []
        var hasNextPage = false

        for movieGenreID in genre.seerrMovieGenreIDs {
            switch await SeerrClient.discoverMovies(
                page: page,
                language: "en",
                genreID: movieGenreID,
                sortBy: "primary_release_date.desc",
                releasedBefore: today
            ) {
            case let .success(response):
                results.append(contentsOf: response.results)
                hasNextPage = hasNextPage || page < (response.totalPages ?? page)

            case .failure:
                break
            }
        }

        for tvGenreID in genre.seerrTVGenreIDs {
            switch await SeerrClient.discoverTV(
                page: page,
                language: "en",
                genreID: tvGenreID,
                sortBy: "first_air_date.desc",
                firstAiredBefore: today
            ) {
            case let .success(response):
                results.append(contentsOf: response.results)
                hasNextPage = hasNextPage || page < (response.totalPages ?? page)

            case .failure:
                break
            }
        }

        return (
            deduplicatedSeerrItems(results.filter { item in
                item.originalLanguage == "en" &&
                    SeerrLibraryMatcher.jellyfinItemType(for: item) != nil &&
                    matchesGenre(item)
            })
            // Movies and series arrive as separate lists; interleave them by date
            // ("yyyy-MM-dd" strings sort chronologically).
            .sorted { ($0.releaseDate ?? $0.firstAirDate ?? "") > ($1.releaseDate ?? $1.firstAirDate ?? "") },
            hasNextPage
        )
    }

    private static let releaseDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Seerr's discover results drift away from the requested genre on later pages,
    /// so check each result's own TMDB genres. Results without genre data are kept.
    private func matchesGenre(_ item: SeerrClient.MediaResult) -> Bool {
        guard let genreIDs = item.genreIds, genreIDs.isNotEmpty else { return true }

        let wantedIDs = item.mediaType == .tv ? genre.seerrTVGenreIDs : genre.seerrMovieGenreIDs
        return genreIDs.contains(where: wantedIDs.contains)
    }

    private func libraryMatch(for result: SeerrClient.MediaResult) async -> BaseItemDto? {
        do {
            return try await SeerrLibraryMatcher.libraryMatch(for: result, using: viewModel)
        } catch {
            return nil
        }
    }

    private func deduplicatedJellyfinItems(_ results: [BaseItemDto]) -> [BaseItemDto] {
        var seenIDs = Set<String>()

        return results.filter { item in
            let key = item.id ?? SeerrLibraryMatcher.mediaSignature(for: item)
            return seenIDs.insert(key).inserted
        }
    }

    private func deduplicatedSeerrItems(_ results: [SeerrClient.MediaResult]) -> [SeerrClient.MediaResult] {
        var seenIDs = Set<String>()

        return results.filter { item in
            seenIDs.insert(SeerrLibraryMatcher.key(for: item)).inserted
        }
    }
}
