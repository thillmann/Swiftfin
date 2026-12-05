//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

extension PlatformItemView.AboutView {

    struct RatingsCard: View {

        let item: BaseItemDto

        @ContentBuilder
        var body: some View {
            Card(title: L10n.ratings) {
                HStack(alignment: .bottom) {
                    if let criticRating = item.criticRating {
                        VStack {
                            Group {
                                if criticRating >= 60 {
                                    Image(.tomatoFresh)
                                } else {
                                    Image(.tomatoRotten)
                                }
                            }
                            .symbolRenderingMode(.multicolor)
                            .foregroundStyle(.green, .red)
                            .font(.title)

                            // swiftlint:disable:next hard_coded_display_string
                            Text("\(criticRating, specifier: "%.0f")")
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }

                    if let communityRating = item.communityRating {
                        VStack {
                            Image(systemName: "star.fill")
                                .symbolRenderingMode(.multicolor)
                                .foregroundStyle(.yellow)
                                .font(.title)

                            // swiftlint:disable:next hard_coded_display_string
                            Text("\(communityRating, specifier: "%.1f")")
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }
                }
            }
        }
    }
}
