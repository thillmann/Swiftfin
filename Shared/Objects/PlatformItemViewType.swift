//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

enum PlatformItemViewType: String, CaseIterable, Displayable, Storable {

    case compactPoster
    case compactLogo
    case cinematic

    var displayText: Text {
        Text(verbatim: displayTitle)
    }

    var displayTitle: String {
        switch self {
        case .compactPoster:
            L10n.compactPoster
        case .compactLogo:
            L10n.compactLogo
        case .cinematic:
            L10n.cinematic
        }
    }
}
