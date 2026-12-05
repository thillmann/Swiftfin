//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import JellyfinAPI
import SwiftUI

@MainActor
struct VideoPlayerOverlayAction: Identifiable {

    let id: UUID

    var focusID: String {
        "player.overlayAction.\(id)"
    }

    let label: AnyView
    let action: @MainActor () -> Void
    let onDismiss: @MainActor () -> Void

    /// Fork: keep the action on screen while the playback controls are visible
    /// (lifted above them on tvOS), instead of only while they are hidden.
    let staysVisibleWithControls: Bool

    init(
        id: UUID = UUID(),
        staysVisibleWithControls: Bool = false,
        action: @escaping @MainActor () -> Void,
        onDismiss: @escaping @MainActor () -> Void = {},
        @ContentBuilder label: () -> some View
    ) {
        self.id = id
        self.label = AnyView(label())
        self.action = action
        self.onDismiss = onDismiss
        self.staysVisibleWithControls = staysVisibleWithControls
    }
}

/// Fork: offers the queue's next item once the credits of the current one start,
/// so viewers can skip them without opening the playback controls.
///
/// Publishes into the item's `VideoPlayerOverlayActionStore` like `MediaSegmentObserver`.
@MainActor
final class PlayNextItemObserver {

    /// Used when neither an outro segment nor a credits chapter is known.
    static let fallbackRemaining: Duration = .seconds(60)

    /// Chapter titles that mark the credits, matched case-insensitively.
    private static let creditsChapterKeywords = ["credit", "outro", "ending", "abspann", "générique"]

    private let store: VideoPlayerOverlayActionStore
    private weak var item: MediaPlayerItem?
    private var observations: Set<AnyCancellable> = []
    private var published: (id: UUID, title: String)?
    /// Set when the viewer dismisses the prompt; cleared once playback leaves the prompt window.
    private var isDismissed = false

    init?(item: MediaPlayerItem) {
        guard let mediaSession = item.mediaSession,
              !item.baseItem.isLiveStream,
              item.baseItem.mediaType == .video,
              let itemID = item.baseItem.id else { return nil }

        self.item = item
        self.store = item.overlayActions

        mediaSession.playbackEvents
            .sink { [weak self] event in
                switch event {
                case .positionChanged, .seekCompleted:
                    self?.update()
                case .seekRequested:
                    break
                }
            }
            .store(in: &observations)

        // Outro segments time the prompt. `MediaSegmentObserver` does not load them
        // when every segment action is turned off, so load them here if needed.
        let userSession = mediaSession.userSession
        let history = store.segmentHistory

        Task { [weak self] in
            guard !history.isLoaded else { return }

            do {
                let values = try await userSession.send(Paths.getItemSegments(itemID: itemID)).value.items ?? []
                guard !Task.isCancelled, let item = self?.item, item.mediaSession?.playbackItem === item else { return }

                history.load(values)
                self?.update()
            } catch {}
        }
        .store(in: &observations)
    }

    isolated deinit {
        withdraw()
    }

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

    private func update() {
        guard let item,
              let mediaSession = item.mediaSession,
              mediaSession.playbackItem === item,
              mediaSession.state == .playback,
              mediaSession.canControlPlayback,
              !mediaSession.isSeeking,
              let nextItem = mediaSession.queue?.nextItem,
              let duration = mediaSession.duration,
              duration > .zero
        else {
            withdraw()
            return
        }

        let start = Self.promptStart(
            duration: duration,
            segments: store.segmentHistory.segments,
            chapters: item.chapters
        )

        guard mediaSession.seconds >= start, mediaSession.seconds < duration else {
            isDismissed = false
            withdraw()
            return
        }

        guard !isDismissed else { return }

        let title = nextItem.item.type == .episode ? L10n.nextEpisode : L10n.nextItem
        guard published?.title != title else { return }

        let id = published?.id ?? UUID()
        published = (id, title)

        store.publish(
            .init(
                id: id,
                staysVisibleWithControls: true,
                action: { [weak self] in self?.playNextItem() },
                onDismiss: { [weak self] in self?.didDismiss(id) }
            ) {
                Label(title, systemImage: "forward.end.fill")
            }
        )
    }

    private func playNextItem() {
        guard let mediaSession = item?.mediaSession,
              mediaSession.state == .playback,
              let nextItem = mediaSession.queue?.nextItem else { return }

        withdraw()
        mediaSession.playNewItem(intent: nextItem)
    }

    private func didDismiss(_ id: UUID) {
        guard published?.id == id else { return }

        // The store already removed the action.
        published = nil
        isDismissed = true
    }

    private func withdraw() {
        guard let published else { return }

        self.published = nil
        store.withdraw(published.id)
    }
}
