//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI

/// Orders library items by when they last aired, which Jellyfin cannot sort by.
///
/// Only as many episodes are requested as are needed to be certain of the order
/// of the requested items, since reading every episode of a library is slow.
@MainActor
final class LastAiredOrder {

    typealias Fetch = (Paths.GetItemsParameters) async throws -> [BaseItemDto]

    private struct Entry {

        let item: BaseItemDto
        var date: Date
        /// Whether `date` is when the item last aired, or only the earliest it could have.
        var isExact: Bool
    }

    private static let episodeBatchSize = 500
    private static let lookupBatchSize = 6
    /// Looking up this many series one by one is quicker than reading
    /// through older episodes to find them.
    private static let maxPendingLookups = 60

    private let fetch: Fetch
    private let isAscending: Bool
    private let parentID: String?

    private var ordered: [BaseItemDto] = []
    /// Items with a date that are not yet ordered.
    private var entries: [Entry] = []
    /// Series without a known date, by ID. Only used when descending.
    private var pendingSeries: [String: BaseItemDto] = [:]
    /// Items that are last in either direction.
    private var undated: [BaseItemDto] = []

    private var episodeStartIndex = 0
    private var isFinished = false

    init(
        items: [BaseItemDto],
        isAscending: Bool,
        parent: any LibraryParent?,
        fetch: @escaping Fetch
    ) {
        self.fetch = fetch
        self.isAscending = isAscending

        // Collections link to series and don't contain their episodes.
        self.parentID = switch parent?.libraryType {
        case .collectionFolder, .folder, .userView: parent?.id
        default: nil
        }

        for item in items {
            if item.type == .series, let id = item.id {
                // The end date of an ended series is when its last episode aired.
                if item.status == "Ended", let endDate = item.endDate {
                    entries.append(.init(item: item, date: endDate, isExact: true))
                } else if !isAscending {
                    pendingSeries[id] = item
                } else if let premiereDate = item.premiereDate {
                    entries.append(.init(item: item, date: premiereDate, isExact: false))
                } else {
                    undated.append(item)
                }
            } else if let premiereDate = item.premiereDate {
                entries.append(.init(item: item, date: premiereDate, isExact: true))
            } else {
                undated.append(item)
            }
        }
    }

    /// The first `count` items, or fewer if there aren't as many.
    func prefix(_ count: Int) async throws -> [BaseItemDto] {
        while ordered.count < count, !isFinished {
            try Task.checkCancellation()

            if isAscending {
                try await orderNextAscending()
            } else {
                try await orderNextDescending()
            }
        }

        return Array(ordered.prefix(count))
    }

    private func finish() {
        ordered += entries.map(\.item) + undated
        entries = []
        undated = []
        isFinished = true
    }

    private func episodeParameters(limit: Int) -> Paths.GetItemsParameters {
        var parameters = Paths.GetItemsParameters()
        parameters.enableImages = false
        parameters.enableTotalRecordCount = false
        parameters.enableUserData = false
        parameters.includeItemTypes = [.episode]
        parameters.isRecursive = true
        parameters.limit = limit
        parameters.maxPremiereDate = Date.now
        parameters.sortBy = [ItemSortBy.premiereDate]
        parameters.sortOrder = [.descending]
        return parameters
    }

    // MARK: descending

    /// Reads the next newest episodes. The first episode found for a series is its
    /// last aired, and anything newer than the oldest episode read is in its final order.
    private func orderNextDescending() async throws {
        var oldestDate: Date?

        if pendingSeries.count <= Self.maxPendingLookups {
            try await lookUpPendingSeries()
        } else {
            var parameters = episodeParameters(limit: Self.episodeBatchSize)
            parameters.parentID = parentID
            parameters.startIndex = episodeStartIndex

            let episodes = try await fetch(parameters)
            episodeStartIndex += episodes.count

            for episode in episodes {
                guard let seriesID = episode.seriesID,
                      let date = episode.premiereDate,
                      let series = pendingSeries.removeValue(forKey: seriesID) else { continue }

                entries.append(.init(item: series, date: date, isExact: true))
            }

            if episodes.count >= Self.episodeBatchSize, pendingSeries.isNotEmpty {
                oldestDate = episodes.last?.premiereDate
            }
        }

        entries.sort { $0.date > $1.date }

        guard let oldestDate else {
            // Series that are left haven't aired an episode.
            undated += pendingSeries.values.sorted { ($0.sortName ?? $0.name ?? "") < ($1.sortName ?? $1.name ?? "") }
            pendingSeries = [:]
            finish()
            return
        }

        let certain = entries.prefix { $0.date >= oldestDate }
        ordered += certain.map(\.item)
        entries.removeFirst(certain.count)
    }

    private func lookUpPendingSeries() async throws {
        var ids = Array(pendingSeries.keys)
        var dates: [String: Date] = [:]

        while ids.isNotEmpty {
            try Task.checkCancellation()
            try await dates.merge(lastAiredDates(forSeries: Array(ids.prefix(Self.lookupBatchSize)))) { $1 }
            ids.removeFirst(min(Self.lookupBatchSize, ids.count))
        }

        for (id, date) in dates {
            guard let series = pendingSeries.removeValue(forKey: id) else { continue }

            entries.append(.init(item: series, date: date, isExact: true))
        }
    }

    // MARK: ascending

    /// A series can't have last aired before it premiered, so only series
    /// that would be next by their premiere have to be looked up.
    private func orderNextAscending() async throws {
        entries.sort { $0.date < $1.date }

        let certain = entries.prefix(while: \.isExact)
        ordered += certain.map(\.item)
        entries.removeFirst(certain.count)

        guard entries.isNotEmpty else {
            finish()
            return
        }

        let ids = entries
            .filter { !$0.isExact }
            .prefix(Self.lookupBatchSize)
            .compactMap(\.item.id)
        let dates = try await lastAiredDates(forSeries: ids)

        for id in ids {
            guard let index = entries.firstIndex(where: { $0.item.id == id }) else { continue }

            if let date = dates[id] {
                entries[index].date = date
                entries[index].isExact = true
            } else {
                undated.append(entries.remove(at: index).item)
            }
        }
    }

    private func lastAiredDates(forSeries ids: [String]) async throws -> [String: Date] {
        try await withThrowingTaskGroup(of: (String, Date?).self) { group in
            for id in ids {
                group.addTask { @MainActor in
                    var parameters = self.episodeParameters(limit: 1)
                    parameters.parentID = id

                    return try await (id, self.fetch(parameters).first?.premiereDate)
                }
            }

            var dates: [String: Date] = [:]
            for try await (id, date) in group {
                dates[id] = date
            }
            return dates
        }
    }
}
