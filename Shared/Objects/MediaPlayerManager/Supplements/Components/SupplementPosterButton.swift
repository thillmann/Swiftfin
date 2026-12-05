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

struct SupplementPosterButton<Item: PlatformPoster, Label: View>: View {

    @AppTheme
    private var theme

    private var accentColor: Color {
        theme.accentColor
    }

    @Environment(\.isSelected)
    private var isSelected

    private let action: () -> Void
    private let item: Item
    private let label: Label

    init(
        item: Item,
        action: @escaping () -> Void,
        @ContentBuilder label: @escaping () -> Label
    ) {
        self.item = item
        self.action = action
        self.label = label()
    }

    @ContentBuilder
    private func overlay(for posterItem: Item) -> some View {
        if isSelected {
            ContainerRelativeShape()
                .stroke(accentColor, lineWidth: UIDevice.isTV ? 12 : 8)
                .clipped()
        }

        #if os(tvOS)
        PosterButtonDefaultOverlay(
            item: posterItem,
            overlayOptions: .default,
            unplayedIndicatorType: .none
        )
        #else
        PosterButtonDefaultOverlay(item: posterItem)
        #endif
    }

    @ContentBuilder
    var body: some View {
        #if os(tvOS)
        VStack(alignment: .leading, spacing: 5) {
            PlatformPosterButton(
                item: item,
                type: .landscape,
                action: action
            ) {
                PosterFallbackContentView(
                    title: item.showTitle ? nil : item.displayTitle,
                    systemName: item.systemImage
                )
            } overlay: {
                overlay(for: item)
            }

            label
        }
        #else
        PlatformPosterButton(
            item: item,
            type: .landscape,
            action: { _ in action() }
        ) {
            label
        }
        .posterOverlay(for: Item.self) { posterItem in
            overlay(for: posterItem)
        }
        #endif
    }
}
