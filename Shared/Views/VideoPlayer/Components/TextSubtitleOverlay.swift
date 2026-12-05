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

    /// Absent outside the player, such as in the Picture in Picture overlay.
    @Environment(VideoPlayer.ViewState.self)
    private var viewState: VideoPlayer.ViewState?

    let snapshot: TextSubtitleSnapshot
    let videoLayout: VideoPlayer.VideoLayout

    /// Fork: the share of the overlay covered by player UI along the bottom edge,
    /// so automatically placed captions sit above it rather than behind it.
    private var bottomInsetFraction: CGFloat {
        #if os(tvOS)
        guard let viewState else { return 0 }

        if viewState.visibleElements.contains(.toolbar) {
            return 0.3
        }

        if viewState.visibleElements.contains(.progress) || viewState.overlayActions.isNotEmpty {
            return 0.18
        }
        #endif

        return 0
    }

    /// Insets for unpositioned captions. `nil` keeps MPVUI's default margins
    /// (8% of each axis, at least 24 points); a lift only raises the bottom one.
    private var captionInsets: EdgeInsets? {
        let fraction = bottomInsetFraction
        guard fraction > 0, overlaySize != .zero else { return nil }

        let horizontal = max(24, overlaySize.width * 0.08)
        let vertical = max(24, overlaySize.height * 0.08)

        return EdgeInsets(
            top: vertical,
            leading: horizontal,
            bottom: max(vertical, overlaySize.height * fraction),
            trailing: horizontal
        )
    }

    /// MPVUI applies `insets` only to automatically placed captions, and server
    /// WebVTT cues usually carry an authored position. While player UI covers the
    /// bottom edge, place primary captions by role so the lift takes effect.
    private var placementPolicy: MPVSubtitlePlacementPolicy {
        bottomInsetFraction > 0 ? .roles : .primaryAuthored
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
        .animation(.easeInOut(duration: 0.25), value: bottomInsetFraction)
        .task {
            for await _ in CaptionPreferences.updates {
                refreshCaptionStyle()
            }
        }
        .onNotification(.applicationDidBecomeActive, perform: refreshCaptionStyle)
    }
}
