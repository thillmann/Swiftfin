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

extension HomeView {

    struct NextUpView: View {

        @Environment(\.posterButtonOverlayOptions)
        private var posterButtonOverlayOptions
        @Environment(\.posterButtonUnplayedIndicatorType)
        private var posterButtonUnplayedIndicatorType

        @Default(.Customization.nextUpPosterType)
        private var nextUpPosterType

        @Router
        private var router

        @ObservedObject
        var viewModel: NextUpLibraryViewModel

        @ContentBuilder
        var body: some View {
            if viewModel.elements.isNotEmpty {
                PlatformPosterHStack(
                    title: L10n.nextUp,
                    type: nextUpPosterType,
                    items: viewModel.elements
                ) { item in
                    PlatformPosterButton(
                        item: item,
                        type: nextUpPosterType,
                        overlayOptions: posterButtonOverlayOptions,
                        unplayedIndicatorType: posterButtonUnplayedIndicatorType
                    ) {
                        router.route(to: .item(item: item))
                    }
                }
            }
        }
    }
}
