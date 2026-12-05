//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI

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

/// Offers the queue's next item once the credits of the current one start,
/// so viewers can skip them without opening the playback controls.
@MainActor
struct PlayNextItemOverlayActionProvider: VideoPlayerOverlayActionProviding {

    /// Used when neither an outro segment nor a credits chapter is known.
    static let fallbackRemaining: Duration = .seconds(60)

    /// Chapter titles that mark the credits, matched case-insensitively.
    private static let creditsChapterKeywords = ["credit", "outro", "ending", "abspann", "générique"]

    let id = "playNextItem"
    let mediaSession: MediaSession

    /// Where the prompt appears: the outro segment, else a credits chapter in the
    /// second half, else shortly before the end.
    static func promptStart(
        duration: Duration,
        segments: [MediaSegment],
        chapters: [ChapterInfo.FullInfo]
    ) -> Duration {
        let secondHalf = duration / 2

        if let outro = segments.last(where: { $0.type == .outro && $0.start >= secondHalf && $0.start < duration }) {
            return outro.start
        }

        let creditsChapter = chapters.first { chapter in
            guard let start = chapter.chapterInfo.startSeconds, start >= secondHalf, start < duration else { return false }

            let title = chapter.displayTitle.lowercased()
            return creditsChapterKeywords.contains { title.contains($0) }
        }

        if let start = creditsChapter?.chapterInfo.startSeconds {
            return start
        }

        return max(.zero, duration - fallbackRemaining)
    }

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

        let start = Self.promptStart(
            duration: duration,
            segments: mediaSession.playbackItem?.segments?.segments ?? [],
            chapters: mediaSession.playbackItem?.chapters ?? []
        )

        guard mediaSession.seconds >= start, mediaSession.seconds < duration else { return [] }

        let title = nextItem.item.type == .episode ? L10n.nextEpisode : L10n.nextItem

        return [VideoPlayerOverlayAction(id: "next", title: title, systemImage: "forward.end.fill") { [weak mediaSession] in
            guard let mediaSession, mediaSession.state == .playback, let nextItem = mediaSession.queue?.nextItem else { return }

            mediaSession.playNewItem(intent: nextItem)
        }]
    }
}
