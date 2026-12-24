//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI

final class LatestInLibraryViewModel: PlatformPagingLibraryViewModel<BaseItemDto>, Identifiable {

    #if os(tvOS)
    override var retainsItemsOnRefresh: Bool {
        true
    }
    #endif

    /// A separate view model for viewing the latest items in a library, so
    /// that sorting them doesn't change what is on the home view.
    ///
    /// The sort isn't remembered as it would replace the sort of the library itself.
    func sortable() -> LatestInLibraryViewModel {
        LatestInLibraryViewModel(
            parent: parent,
            filters: .recent,
            remembersSort: false
        )
    }

    override func get(page: Int) async throws -> [BaseItemDto] {
        // The endpoint has no pages.
        guard page == 0 else { return [] }

        return try await sorted(latestItems())
    }

    // MARK: sort

    /// The endpoint is always newest first, so other sorts are applied here.
    private func sorted(_ items: [BaseItemDto]) async throws -> [BaseItemDto] {
        guard let filters = filterViewModel?.currentFilters,
              let sortBy = filters.sortBy.first else { return items }

        let isAscending = filters.sortOrder.first == .ascending

        // Items without a value are last in either direction.
        func sorted<Value>(
            by value: (BaseItemDto) -> Value?,
            _ isBefore: (Value, Value) -> Bool
        ) -> [BaseItemDto] {
            let valued = items.compactMap { item in value(item).map { (item: item, value: $0) } }
            let ordered = valued.sorted {
                isAscending ? isBefore($0.value, $1.value) : isBefore($1.value, $0.value)
            }

            return ordered.map(\.item) + items.filter { value($0) == nil }
        }

        switch sortBy {
        case .sortName:
            return sorted(by: { $0.sortName ?? $0.name }) { $0.localizedStandardCompare($1) == .orderedAscending }

        case .premiereDate:
            return sorted(by: \.premiereDate, <)

        case .criticRating:
            return sorted(by: \.criticRating, <)

        case .lastAired:
            let order = LastAiredOrder(items: items, isAscending: isAscending, parent: parent) { [weak self] parameters in
                guard let self else { throw CancellationError() }

                return try await send(Paths.getItems(parameters: parameters)).value.items ?? []
            }

            return try await order.prefix(items.count)

        default:
            return isAscending ? items.reversed() : items
        }
    }

    private func latestItems() async throws -> [BaseItemDto] {
        let parameters = try parameters(user: authenticatedUser)
        let request = Paths.getLatestMedia(parameters: parameters)
        let response = try await send(request)

        #if os(tvOS)
        if parent?.supportedItemTypes == [.series] {
            return try await seriesItems(for: response.value)
                .filter { !$0.isUnmatchedSeriesPlaceholder }
        }
        #endif

        return response.value.filter { !$0.isUnmatchedSeriesPlaceholder }
    }

    #if os(tvOS)
    private func seriesItems(for latestItems: [BaseItemDto]) async throws -> [BaseItemDto] {
        var seenSeriesIDs: Set<String> = []
        let seriesIDs = latestItems
            .compactMap { item in
                item.type == .series ? item.id : item.seriesID
            }
            .filter { seenSeriesIDs.insert($0).inserted }

        guard seriesIDs.isNotEmpty else { return [] }

        var parameters = Paths.GetItemsParameters()
        parameters.enableUserData = true
        parameters.fields = .MinimumFields
        parameters.ids = seriesIDs
        parameters.includeItemTypes = [.series]
        parameters.limit = seriesIDs.count

        let request = Paths.getItems(parameters: parameters)
        let response = try await send(request)
        let itemsByID = Dictionary(
            (response.value.items ?? []).compactMap { item in
                item.id.map { ($0, item) }
            },
            uniquingKeysWith: { first, _ in first }
        )

        return seriesIDs.compactMap { itemsByID[$0] }
    }
    #endif

    private func parameters(user: UserState) -> Paths.GetLatestMediaParameters {
        var parameters = Paths.GetLatestMediaParameters()
        parameters.parentID = parent?.id
        parameters.fields = ItemFields.MinimumFields + [.sortName]
        parameters.enableUserData = true
        parameters.limit = pageSize

        #if os(tvOS)
        parameters.isGroupItems = parent?.supportedItemTypes == [.series]
        #endif

        if user.data.configuration?.isHidePlayedInLatest == true {
            parameters.isPlayed = false
        }

        return parameters
    }
}
