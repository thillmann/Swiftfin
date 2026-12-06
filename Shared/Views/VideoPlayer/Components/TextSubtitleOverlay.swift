//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import MediaAccessibilityKit
import MPVUI
import SwiftUI

// TODO: Look at adjusting size based on available size (PiP, portrait)

struct TextSubtitleOverlay: View {

    @Environment(\.scenePhase)
    private var scenePhase

    let snapshot: TextSubtitleSnapshot
    let videoLayout: VideoPlayer.VideoLayout
    var reportCaptions: (@MainActor ([String]) -> Void)? = TextSubtitleReporting.reportToSystem

    @ContentBuilder
    var body: some View {
        TextSubtitleOverlayContent(snapshot: snapshot, videoLayout: videoLayout)
            .modifier(
                TextSubtitleReporting(
                    snapshot: snapshot,
                    isVisible: scenePhase == .active,
                    reportCaptions: reportCaptions
                )
            )
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(snapshot.text)
            .accessibilityHidden(snapshot.isEmpty)
    }
}

private struct TextSubtitleOverlayContent: View {

    @AdaptiveLayout
    private var viewLayout

    @State
    private var captionStyle = Self.currentSystemStyle
    @State
    private var overlaySize: CGSize = .zero
    @State
    private var overlayGlobalFrame: CGRect = .zero

    /// Absent outside the player, such as in the Picture in Picture overlay.
    @Environment(VideoPlayer.ViewState.self)
    private var viewState: VideoPlayer.ViewState?

    let snapshot: TextSubtitleSnapshot
    let videoLayout: VideoPlayer.VideoLayout

    /// Fork: how far player UI covers the overlay's bottom edge, in points,
    /// so captions sit above it rather than behind it.
    private var bottomLift: CGFloat {
        guard let viewState, overlaySize != .zero else { return 0 }

        #if os(tvOS)
        if viewState.visibleElements.contains(.toolbar) {
            return overlaySize.height * 0.3
        }

        if viewState.visibleElements.contains(.progress) || viewState.overlayActions.isNotEmpty {
            return overlaySize.height * 0.18
        }

        return 0
        #else
        guard overlayGlobalFrame != .zero else { return 0 }

        // The lowest point captions may reach: above the home indicator, and above
        // the scrubber while it is shown. The player layer can extend past the
        // screen in landscape, so measure against the controls layer instead.
        var visibleBottom = (viewState.controlsBottomInGlobal ?? overlayGlobalFrame.maxY) - viewState.systemInsets.bottom
        var gap: CGFloat = 24

        if viewState.isPresentingProgress, let progressTop = viewState.progressTopInGlobal {
            visibleBottom = min(visibleBottom, progressTop)
            gap = 16
        }

        let covered = overlayGlobalFrame.maxY - visibleBottom
        return covered > 0 ? covered + gap : 0
        #endif
    }

    /// Insets for unpositioned captions. `nil` keeps MPVUI's default margins
    /// (8% of each axis, at least 24 points); a lift only raises the bottom one.
    private var captionInsets: EdgeInsets? {
        let lift = bottomLift
        guard lift > 0 else { return nil }

        let horizontal = max(24, overlaySize.width * 0.08)
        let vertical = max(24, overlaySize.height * 0.08)

        return EdgeInsets(
            top: vertical,
            leading: horizontal,
            bottom: max(vertical, lift),
            trailing: horizontal
        )
    }

    /// MPVUI applies `insets` only to automatically placed captions, and server
    /// WebVTT cues usually carry an authored position. While player UI covers the
    /// bottom edge, place primary captions by role so the lift takes effect.
    private var placementPolicy: MPVSubtitlePlacementPolicy {
        captionInsets != nil ? .roles : .primaryAuthored
    }

    private var basePointSize: CGFloat {
        viewLayout.value(standard: 21, large: 36)
    }

    private static var currentSystemStyle: CaptionStyle {
        if #available(iOS 26, tvOS 26, *), let profile = CaptionProfile.active {
            return profile.style
        }

        return .current
    }

    private func refreshCaptionStyle() {
        captionStyle = Self.currentSystemStyle
    }

    @ContentBuilder
    var body: some View {
        let pointSize = basePointSize * captionStyle.text.sizeScale.resolved(contentValue: nil)

        MPVTextSubtitleOverlay(
            snapshot: snapshot,
            videoFrame: videoLayout.videoFrame(in:),
            placementPolicy: placementPolicy,
            automaticPlacement: .container,
            insets: captionInsets,
            spacing: pointSize * 0.25
        ) { region in
            CaptionText(
                region.text,
                baseSize: basePointSize,
                style: captionStyle
            )
            .lineSpacing(pointSize * 0.12)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { overlaySize = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { overlayGlobalFrame = $0 }
        .animation(.easeInOut(duration: 0.25), value: bottomLift)
        .task {
            for await _ in CaptionPreferences.updates {
                refreshCaptionStyle()
            }
        }
        .onNotification(.applicationDidBecomeActive, perform: refreshCaptionStyle)
    }
}
