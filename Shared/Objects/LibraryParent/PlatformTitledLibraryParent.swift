//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI
import SwiftUI

// Fork: upstream's "Accessible Format Styles" (#2538) left `Displayable` with only
// `displayText: Text`, and `TitledLibraryParent` now stores only `Text`. The fork's
// paging libraries, "Latest in" rows and navigation titles need a plain String.

/// A type with a plain String title.
protocol PlatformTitled {

    var displayTitle: String { get }
}

extension BaseItemDto: PlatformTitled {}
extension BaseItemPerson: PlatformTitled {}
extension NameIDPair: PlatformTitled {}

extension LibraryParent {

    /// The parent's title as a String, when it has one.
    var platformDisplayTitle: String? {
        (self as? PlatformTitled)?.displayTitle
    }
}

/// The fork's String-titled `LibraryParent`, as `TitledLibraryParent` was before #2538.
struct PlatformTitledLibraryParent: LibraryParent, PlatformTitled {

    let displayTitle: String
    let id: String?
    let libraryType: BaseItemKind? = nil

    var displayText: Text {
        Text(verbatim: displayTitle)
    }

    var pagingLibraryID: String {
        id ?? displayTitle
    }

    init(displayTitle: String, id: String? = nil) {
        self.displayTitle = displayTitle
        self.id = id
    }
}
