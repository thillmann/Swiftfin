//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// Fork: set by player views that draw `VideoPlayerDimmingOverlay` themselves,
/// between the video and their captions, so the container does not dim the
/// captions as well.
struct VideoPlayerDrawsDimmingKey: PreferenceKey {

    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The dimming shown behind the iOS player controls. Player views place it
/// above the video and below their caption overlay.
struct VideoPlayerDimmingOverlay: View {

    /// Absent outside the player, such as in the Picture in Picture overlay.
    @Environment(VideoPlayer.ViewState.self)
    private var viewState: VideoPlayer.ViewState?

    static func isPresented(in viewState: VideoPlayer.ViewState) -> Bool {
        #if os(iOS)
        !viewState.isTabletop && viewState.visibleElements.contains(.dimming)
        #else
        false
        #endif
    }

    @ContentBuilder
    var body: some View {
        Color.black
            .opacity(viewState.map(Self.isPresented) == true ? 0.5 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .preference(key: VideoPlayerDrawsDimmingKey.self, value: viewState != nil)
    }
}
