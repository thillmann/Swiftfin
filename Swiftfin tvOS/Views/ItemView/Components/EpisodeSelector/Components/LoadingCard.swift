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

        /// Position in the placeholder row; varies the placeholder text lengths.
        var index: Int = 0

        // Fixed lengths keep the redacted bars stable across redraws,
        // instead of resizing whenever the view is re-evaluated.
        private static let subHeaderLengths = [9, 8, 10, 9]
        private static let headerLengths = [16, 13, 18, 14]
        private static let contentLengths = [64, 42, 70, 50]

        private func placeholder(_ lengths: [Int]) -> String {
            String(repeating: "X", count: lengths[index % lengths.count])
        }

        @ContentBuilder
        var body: some View {
            VStack(alignment: .leading) {
                Button {} label: {
                    PosterFallbackContentView(
                        title: nil,
                        systemName: "film"
                    )
                    .posterStyle(.landscape)
                }
                .buttonStyle(.card)
                .disabled(true)
                .posterShadow()

                SeriesEpisodeSelector.EpisodeContent(
                    subHeader: placeholder(Self.subHeaderLengths),
                    header: placeholder(Self.headerLengths),
                    content: placeholder(Self.contentLengths)
                )
                .redacted(reason: .placeholder)
            }
        }
    }
}
