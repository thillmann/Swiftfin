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

    struct StudiosHStack: View {

        @Router
        private var router

        let studios: [NameIDPair]

        @ContentBuilder
        var body: some View {
            PillHStack(
                title: L10n.studios,
                items: studios
            ) { studio in
                let viewModel = ItemLibraryViewModel(parent: studio, filters: .library)
                router.route(to: .library(viewModel: viewModel))
            }
        }
    }
}
