//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

// TODO: make queue for parts

extension PlatformItemView {

    struct AdditionalPartsHStack: View {

        @Router
        private var router

        @PlayMedia
        private var playMedia

        let items: [BaseItemDto]

        @ContentBuilder
        var body: some View {
            PlatformPosterHStack(
                title: L10n.additionalParts.localizedCapitalized,
                type: .landscape,
                items: items
            ) { item, _ in
                guard let mediaSource = item.mediaSources?.first else { return }

                playMedia(item: item, mediaSource: mediaSource)
            }
        }
    }
}
