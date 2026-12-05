//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

extension PlatformItemView {

    struct SpecialFeaturesHStack: View {

        @Router
        private var router

        let items: [BaseItemDto]

        @ContentBuilder
        var body: some View {
            PlatformPosterHStack(
                title: L10n.specialFeatures,
                type: .landscape,
                items: items,
                overlayOptions: []
            ) { item in
                guard let mediaSource = item.mediaSources?.first else { return }

//                router.route(
//                    to: .videoPlayer(manager: OnlineVideoPlayerManager(item: item, mediaSource: mediaSource))
//                )
            }
        }
    }
}
