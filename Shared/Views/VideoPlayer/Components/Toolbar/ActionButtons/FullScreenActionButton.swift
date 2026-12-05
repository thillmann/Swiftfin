//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(iOS)
import SwiftUI

extension VideoPlayer.PlaybackControls.Toolbar.ActionButtons {

    /// Rotates the iPhone player between portrait and landscape without turning the device.
    /// The rest of the app stays portrait; only the player allows landscape.
    struct FullScreen: View {

        @Environment(ViewState.self)
        private var viewState

        private var isLandscape: Bool {
            viewState.layoutSize.width > viewState.layoutSize.height
        }

        @ContentBuilder
        var body: some View {
            Button(
                isLandscape ? L10n.exitFullScreen : L10n.fullScreen,
                systemImage: isLandscape ?
                    "arrow.down.right.and.arrow.up.left.rectangle" :
                    "arrow.up.left.and.arrow.down.right.rectangle"
            ) {
                rotate(toLandscape: !isLandscape)
                viewState.refreshAutoDismiss()
            }
            .labelStyle(.iconOnly)
        }

        private func rotate(toLandscape: Bool) {
            guard let windowScene = UIApplication.shared
                .connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })
            else { return }

            let orientations: UIInterfaceOrientationMask = if toLandscape {
                // Follow the side the device is already tilted to, if any.
                UIDevice.current.orientation == .landscapeRight ? .landscapeLeft : .landscapeRight
            } else {
                .portrait
            }

            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientations))
        }
    }
}
#endif
