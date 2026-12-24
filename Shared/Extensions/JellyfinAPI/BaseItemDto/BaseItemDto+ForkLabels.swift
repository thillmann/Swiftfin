//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI

// Fork: upstream replaced these String labels with `Text` format styles in
// "Accessible Format Styles" (#2538). The fork's own screens (cinematic heroes,
// poster overlays, downloads, library rows and the item scroll views) build their
// labels from Strings, so the previous implementations are kept here unchanged.
extension BaseItemDto {

    /// "S1E2"-style label, as before #2538.
    var seasonEpisodeLabel: String? {
        guard let seasonNo = parentIndexNumber, let episodeNo = indexNumber else { return nil }

        return L10n.seasonAndEpisode(String(seasonNo), String(episodeNo))
    }

    /// The parent's name (album, series, artist or channel), as a String.
    var parentTitleLabel: String? {
        switch type {
        case .audio:
            album
        case .episode, .season:
            seriesName
        case .musicAlbum:
            albumArtist
        case .liveTvProgram, .program, .tvProgram:
            channelName
        default:
            nil
        }
    }

    /// Abbreviated runtime, such as "1h 30m".
    var runTimeLabel: String? {
        let timeHMSFormatter: DateComponentsFormatter = {
            let formatter = DateComponentsFormatter()
            formatter.unitsStyle = .abbreviated
            formatter.allowedUnits = [.hour, .minute]

            return formatter
        }()

        guard let runTimeTicks,
              let text = timeHMSFormatter.string(from: Double(runTimeTicks / 10_000_000)) else { return nil }

        return text
    }

    /// Abbreviated time left, or time since start for an airing program.
    var progressLabel: String? {
        guard let forkProgressInterval else { return nil }

        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated

        return formatter.string(from: forkProgressInterval)
    }

    private var forkProgressInterval: TimeInterval? {
        if let currentProgram {
            return currentProgram.forkProgressInterval
        }

        if let playbackPositionTicks = userData?.playbackPositionTicks,
           let totalTicks = runTimeTicks,
           playbackPositionTicks != 0,
           totalTicks != 0 {
            return TimeInterval((totalTicks - playbackPositionTicks) / 10_000_000)
        } else if isAiring, let startDate {
            return Date.now.timeIntervalSince(startDate)
        } else {
            return nil
        }
    }
}
