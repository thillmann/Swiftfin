//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

@MainActor
protocol VideoPlayerOverlayActionProviding {

    var id: String { get }
    var overlayActions: [VideoPlayerOverlayAction] { get }
}

@MainActor
struct VideoPlayerOverlayAction: Identifiable {

    let id: String
    let title: String
    let systemImage: String?
    let action: @MainActor () -> Void

    init(
        id: String,
        title: String,
        systemImage: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}

/// Offers the queue's next item during the final seconds of the current one,
/// so viewers can skip the credits without opening the playback controls.
@MainActor
struct PlayNextItemOverlayActionProvider: VideoPlayerOverlayActionProviding {

    static let remainingThreshold: Duration = .seconds(30)

    let id = "playNextItem"
    let mediaSession: MediaSession

    var overlayActions: [VideoPlayerOverlayAction] {
        guard let queue = mediaSession.queue,
              let nextItem = queue.nextItem,
              mediaSession.state == .playback,
              mediaSession.canControlPlayback,
              !mediaSession.isSeeking,
              !mediaSession.item.isLiveStream,
              let duration = mediaSession.playbackState.duration ?? mediaSession.item.runtime,
              duration > .zero
        else { return [] }

        let remaining = duration - mediaSession.seconds
        guard remaining > .zero, remaining <= Self.remainingThreshold else { return [] }

        let title = nextItem.item.type == .episode ? L10n.nextEpisode : L10n.nextItem

        return [VideoPlayerOverlayAction(id: "next", title: title, systemImage: "forward.end.fill") { [weak mediaSession] in
            guard let mediaSession, mediaSession.state == .playback, let nextItem = mediaSession.queue?.nextItem else { return }

            mediaSession.playNewItem(intent: nextItem)
        }]
    }
}
