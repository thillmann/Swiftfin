//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import Defaults
import Get
import JellyfinAPI
import OrderedCollections
import SwiftUI

@MainActor
final class ItemLibraryViewModel: PlatformPagingLibraryViewModel<BaseItemDto> {

    /// Items fetched past the end of the last page, held for the next one.
    private var pendingItems: [BaseItemDto] = []
    /// Server offset of the next unfetched item. Pages are filled on the client,
    /// so this drifts from `page * pageSize` once items are filtered out.
    private var serverStartIndex = 0
    private var matchesAnyGenre = false
    private var lastAiredOrder: LastAiredOrder?
    /// Every item, for libraries the server doesn't sort as requested.
    private var sortedItems: [BaseItemDto]?

    convenience init(
        title: String,
        id: String?,
        matchingAnyGenre genres: [ItemGenre],
        itemTypes: [BaseItemKind]
    ) {
        self.init(
            title: title,
            id: id,
            filters: .init(
                genres: genres,
                itemTypes: itemTypes,
                // Genre pages show the newest releases first.
                sortBy: [ItemSortBy.premiereDate],
                sortOrder: [ItemSortOrder.descending]
            )
        )
        self.matchesAnyGenre = true
    }

    // MARK: get

    /// Genres that every item must have, which is checked on the client.
    private var requiredGenres: Set<String> {
        // Jellyfin treats multiple genre values as alternatives. Preserve that
        // behavior for taxonomy aliases, while normal user-selected filters
        // must match every selected genre.
        guard let filters = filterViewModel?.currentFilters,
              filters.genres.count > 1,
              !matchesAnyGenre else { return [] }

        return Set(filters.genres.map { $0.value.lowercased() })
    }

    private func matchesGenres(_ item: BaseItemDto, _ requiredGenres: Set<String>) -> Bool {
        guard requiredGenres.isNotEmpty else { return true }

        let itemGenres = Set((item.genres ?? []).map { $0.lowercased() })
        return requiredGenres.isSubset(of: itemGenres)
    }

    override func get(page: Int) async throws -> [BaseItemDto] {
        if filterViewModel?.currentFilters.sortBy.first == ItemSortBy.lastAired {
            return try await getLastAired(page: page)
        }

        guard let sortBy = filterViewModel?.currentFilters.sortBy.first,
              [.sortName, .dateCreated, .premiereDate].contains(sortBy)
        else {
            return try await getItems(page: page)
        }

        if page == 0 {
            sortedItems = nil

            let items = try await getItems(page: page)

            if items.count < pageSize {
                return items.sorted(by: isInSortOrder)
            } else if isSorted(items) {
                return items
            }

            let allItems = try await getAllItems()
            try Task.checkCancellation()
            sortedItems = allItems.sorted(by: isInSortOrder)
        }

        guard let sortedItems else {
            return try await getItems(page: page)
        }

        return Array(sortedItems.dropFirst(page * pageSize).prefix(pageSize))
    }

    private func getItems(page: Int) async throws -> [BaseItemDto] {
        let requiredGenres = requiredGenres
        let fields = ItemFields.MinimumFields + [.dateCreated, .sortName] + (requiredGenres.isEmpty ? [] : [.genres])

        if page == 0 {
            pendingItems = []
            serverStartIndex = 0
        }

        var items = pendingItems
        pendingItems = []

        // Keep fetching until the page is full, so client-side filtering
        // doesn't end paging early with a short page.
        while items.count < pageSize {
            var parameters = itemParameters(for: nil)
            parameters.fields = fields
            parameters.limit = pageSize
            parameters.startIndex = serverStartIndex

            let response = try await send(Paths.getItems(parameters: parameters))
            let candidates = response.value.items ?? []
            serverStartIndex += candidates.count

            let matchingItems = processedItems(candidates).filter { matchesGenres($0, requiredGenres) }
            let availableSlots = pageSize - items.count

            items.append(contentsOf: matchingItems.prefix(availableSlots))
            pendingItems.append(contentsOf: matchingItems.dropFirst(availableSlots))

            guard candidates.count >= pageSize else { break }
        }

        return items
    }

    /// Every item in the library, in no particular order.
    private func getAllItems() async throws -> [BaseItemDto] {
        let requiredGenres = requiredGenres
        let batchSize = 500

        var parameters = itemParameters(for: nil)
        parameters.enableTotalRecordCount = false
        parameters.fields = ItemFields.MinimumFields + [.dateCreated, .sortName] + (requiredGenres.isEmpty ? [] : [.genres])
        parameters.limit = batchSize
        parameters.sortBy = [ItemSortBy.sortName]
        parameters.sortOrder = [.ascending]

        var candidates: [BaseItemDto] = []
        var batchCount = batchSize

        while batchCount >= batchSize {
            try Task.checkCancellation()

            parameters.startIndex = candidates.count
            let batch = try await send(Paths.getItems(parameters: parameters)).value.items ?? []
            candidates += batch
            batchCount = batch.count
        }

        return processedItems(candidates).filter { matchesGenres($0, requiredGenres) }
    }

    // MARK: sort

    private var isAscending: Bool {
        filterViewModel?.currentFilters.sortOrder.first == .ascending
    }

    /// The server also uses the start of the production year for items without a release date.
    private func releaseDate(of item: BaseItemDto) -> Date? {
        item.premiereDate ?? item.productionYear.flatMap {
            DateComponents(calendar: .init(identifier: .gregorian), timeZone: .gmt, year: $0).date
        }
    }

    /// Whether the first item goes before the second when sorting by name, date added or release date.
    private func isInSortOrder(_ lhs: BaseItemDto, _ rhs: BaseItemDto) -> Bool {
        let sortBy = filterViewModel?.currentFilters.sortBy.first

        if sortBy == .dateCreated || sortBy == .premiereDate {
            let lhsDate = sortBy == .dateCreated ? lhs.dateCreated : releaseDate(of: lhs)
            let rhsDate = sortBy == .dateCreated ? rhs.dateCreated : releaseDate(of: rhs)

            // Items without a date are last in either direction.
            guard let lhsDate else { return false }
            guard let rhsDate else { return true }

            return isAscending ? lhsDate < rhsDate : lhsDate > rhsDate
        }

        let result = (lhs.sortName ?? lhs.displayTitle).localizedStandardCompare(rhs.sortName ?? rhs.displayTitle)
        return result == (isAscending ? .orderedAscending : .orderedDescending)
    }

    /// Some libraries, such as those made by plugins, have their own order that
    /// the server returns even if a different sort is requested.
    ///
    /// The server compares numbers and symbols differently, so a few items may
    /// be out of place. Many more are when the items aren't sorted.
    private func isSorted(_ items: [BaseItemDto]) -> Bool {
        let misplacedCount = zip(items, items.dropFirst())
            .count(where: { isInSortOrder($1, $0) })

        return misplacedCount * 4 <= items.count
    }

    // MARK: last aired

    private func getLastAired(page: Int) async throws -> [BaseItemDto] {
        if page == 0 {
            lastAiredOrder = nil
            lastAiredOrder = try await makeLastAiredOrder()
        }

        guard let lastAiredOrder else { return [] }

        let items = try await lastAiredOrder.prefix((page + 1) * pageSize)
        return Array(items.dropFirst(page * pageSize))
    }

    private func makeLastAiredOrder() async throws -> LastAiredOrder {
        try await LastAiredOrder(
            items: getAllItems(),
            isAscending: isAscending,
            parent: parent
        ) { [weak self] parameters in
            guard let self else { throw CancellationError() }

            return try await send(Paths.getItems(parameters: parameters)).value.items ?? []
        }
    }

    private func processedItems(_ items: [BaseItemDto]) -> [BaseItemDto] {
        // 1 - only care to keep collections that hold valid items
        // 2 - drop series Jellyfin made from downloads it could not match
        // 3 - if parent is type `folder`, then we are in a folder-view
        //     context so change `collectionFolder` types to `folder`
        //     for better view handling
        items
            .filter { item in
                if let collectionType = item.collectionType {
                    return CollectionType.supportedCases.contains(collectionType)
                }

                return !item.isUnmatchedSeriesPlaceholder
            }
            .map { item in
                if parent?.libraryType == .folder, item.type == .collectionFolder {
                    return item.mutating(\.type, with: .folder)
                }

                return item
            }
    }

    // MARK: item parameters

    private func itemParameters(for page: Int?) -> Paths.GetItemsParameters {
        var parameters = Paths.GetItemsParameters()

        parameters.enableUserData = true
        parameters.fields = .MinimumFields

        // Default values, expected to be overridden
        // by parent or filters
        parameters.includeItemTypes = BaseItemKind.supportedCases
        parameters.sortOrder = [.ascending]
        parameters.sortBy = [ItemSortBy.name]

        // Recursive should only apply to parents/folders and not to baseItems
        parameters.isRecursive = (parent as? BaseItemDto)?.isRecursiveCollection ?? true

        // Parent
        if let parent {
            parameters = parent.setParentParameters(parameters)
        }

        // Page size
        if let page {
            parameters.limit = pageSize
            parameters.startIndex = page * pageSize
        }

        // Filters
        if let filterViewModel {
            let filters = filterViewModel.currentFilters
            parameters.filters = filters.traits
            if filters.genres.isNotEmpty, filters.genres.allSatisfy({ $0.id != nil }) {
                parameters.genreIDs = filters.genres.compactMap(\.id)
            } else {
                parameters.genres = filters.genres.map(\.value)
            }
            // Libraries with their own order return it for the name sort.
            let isDefaultSort = filters.sortBy.first == ItemSortBy.default
            parameters.sortBy = isDefaultSort ? [ItemSortBy.sortName] : filters.sortBy
            parameters.sortOrder = isDefaultSort ? [ItemSortOrder.ascending] : filters.sortOrder

            // Items such as folders have no release date, so keep those by name.
            if filters.sortBy == [.premiereDate] {
                parameters.sortBy = [ItemSortBy.premiereDate, ItemSortBy.sortName]
                parameters.sortOrder = [isAscending ? .ascending : .descending, .ascending]
            }

            parameters.tags = filters.tags.map(\.value)
            parameters.years = filters.years.compactMap { Int($0.value) }

            // Only set filtering on item types if selected, where
            // supported values should have been set by the parent.
            if filters.itemTypes.isNotEmpty {
                parameters.includeItemTypes = filters.itemTypes
            }

            if filters.letter.first?.value == "#" {
                parameters.nameLessThan = "A"
            } else {
                parameters.nameStartsWith = filters.letter
                    .map(\.value)
                    .first(where: { $0 != "#" })
            }

            // Random sort won't take into account previous items, so
            // manual exclusion is necessary. This could possibly be
            // a performance issue for loading pages after already loading
            // many items, but there's nothing we can do about that.
            if filters.sortBy.first == ItemSortBy.random {
                parameters.excludeItemIDs = elements.compactMap(\.id)
            }
        }

        return parameters
    }

    // MARK: getRandomItem

    override func getRandomItem() async -> BaseItemDto? {
        guard userSession != nil else { return nil }

        var parameters = itemParameters(for: nil)
        parameters.limit = 5
        parameters.sortBy = [ItemSortBy.random]

        let request = Paths.getItems(parameters: parameters)
        let response = try? await send(request)

        return response?.value.items?.first { !$0.isUnmatchedSeriesPlaceholder }
    }
}
