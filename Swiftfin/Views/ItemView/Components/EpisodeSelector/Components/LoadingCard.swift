//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

extension SeriesEpisodeSelector {

    struct LoadingCard: View {

        @ContentBuilder
        var body: some View {
            PosterLoadingPlaceholder(
                type: .landscape,
                additionalHeight: EpisodeCardLayout.footerHeight - EpisodeCardLayout.fadeOverlap,
                systemName: "film"
            )
        }
    }
}
