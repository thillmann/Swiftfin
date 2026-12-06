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

/// The dimming and bottom gradient shown behind the player controls.
///
/// The container draws it over the whole player view by default. Players that
/// draw their own captions place it above the video and below those captions
/// instead, so captions keep full contrast while the controls are visible.
struct VideoPlayerDimmingOverlay: View {

    /// Absent outside the player, such as in the Picture in Picture overlay.
    @Environment(VideoPlayer.ViewState.self)
    private var viewState: VideoPlayer.ViewState?

    /// Marks the overlay as drawn by the player view. The container's own copy
    /// passes `false` so it does not suppress itself.
    var reportsDrawing = true

    static func isPresented(in viewState: VideoPlayer.ViewState) -> Bool {
        !viewState.isTabletop && viewState.visibleElements.contains(.dimming)
    }

    @ContentBuilder
    var body: some View {
        ZStack {
            if let viewState {
                let isPresented = Self.isPresented(in: viewState)

                #if os(iOS)
                Color.black
                    .opacity(isPresented ? 0.5 : 0)
                #endif

                Group {
                    if viewState.isPresentingFullScreenSupplement {
                        Color.black.opacity(0.8)
                    } else {
                        GeometryReader { geometry in
                            LinearGradient(stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .black.opacity(0.04), location: 0.25),
                                .init(color: .black.opacity(0.18), location: 0.45),
                                .init(color: .black.opacity(0.42), location: 0.68),
                                .init(color: .black.opacity(0.68), location: 0.86),
                                .init(color: .black.opacity(0.82), location: 1),
                            ], startPoint: .top, endPoint: .bottom)
                                .frame(height: geometry.size.height * 0.55)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                }
                .isVisible(isPresented)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .preference(key: VideoPlayerDrawsDimmingKey.self, value: reportsDrawing && viewState != nil)
    }
}
