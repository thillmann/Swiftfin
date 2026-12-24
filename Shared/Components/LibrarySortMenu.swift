//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

struct LibrarySortMenu: View {

    let viewModel: FilterViewModel
    /// Movies don't air, so libraries with only movies leave out last aired.
    let showsLastAired: Bool
    /// Libraries can have their own order on the server.
    let showsDefault: Bool
    var labelPadding: CGFloat = 0

    private var options: [ItemSortBy] {
        [ItemSortBy.sortName, ItemSortBy.dateCreated, ItemSortBy.premiereDate]
            .prepending(.default, if: showsDefault)
            .appending(.lastAired, if: showsLastAired)
            .appending(.criticRating)
    }

    private var sortBy: Binding<ItemSortBy> {
        Binding {
            viewModel.currentFilters.sortBy.first ?? .sortName
        } set: { newValue in
            // Newest and highest rated are first, while names start from A.
            viewModel.currentFilters = viewModel.currentFilters
                .mutating(\.sortBy, with: [newValue])
                .mutating(\.sortOrder, with: [
                    [.default, .sortName].contains(newValue) ? .ascending : .descending,
                ])
        }
    }

    private var sortOrder: Binding<ItemSortOrder> {
        Binding {
            viewModel.currentFilters.sortOrder.first ?? .ascending
        } set: { newValue in
            viewModel.currentFilters.sortOrder = [newValue]
        }
    }

    private func title(for option: ItemSortBy) -> String {
        switch option {
        case .sortName:
            L10n.name
        case .dateCreated:
            L10n.dateAdded
        case .premiereDate:
            L10n.releaseDate
        case .lastAired:
            L10n.lastAired
        default:
            option.displayTitle
        }
    }

    @ContentBuilder
    var body: some View {
        Menu {
            Picker(L10n.sort, selection: sortBy) {
                ForEach(options, id: \.self) { option in
                    Text(title(for: option))
                        .tag(option)
                }
            }

            if sortBy.wrappedValue != .default {
                Picker(L10n.order, selection: sortOrder) {
                    ForEach(ItemSortOrder.allCases, id: \.self) { order in
                        Text(order.displayTitle)
                            .tag(order)
                    }
                }
            }
        } label: {
            #if os(tvOS)
            Label(title(for: sortBy.wrappedValue), systemImage: "arrow.up.arrow.down")
            #else
            Image(systemName: "arrow.up.arrow.down")
                .padding(labelPadding)
            #endif
        }
        .pickerStyle(.inline)
        .accessibilityLabel(L10n.sort)
        .accessibilityValue(title(for: sortBy.wrappedValue))
    }
}
