//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CoreTransferable
import JellyfinAPI
import SwiftUI

extension MediaSourceInfo: Displayable {

    var displayTitle: String {
        name ?? .emptyDash
    }

    var displayText: Text {
        displayTitle
    }
}

extension MediaSourceInfo {

    var supportedBitrates: [PlaybackBitrate] {
        let bitrates: [PlaybackBitrate] = if videoStreams?.isNotEmpty == true {
            PlaybackBitrate.videoBitrates
        } else if audioStreams?.isNotEmpty == true {
            PlaybackBitrate.audioBitrates
        } else {
            PlaybackBitrate.allCases
        }

        guard let bitrate else { return bitrates }

        return bitrates.filter {
            $0 == .max || $0.rawValue <= bitrate
        }
    }

    var audioStreams: [MediaStream]? {
        mediaStreams?.filter { $0.type == .audio }
    }

    var subtitleStreams: [MediaStream]? {
        mediaStreams?.filter { $0.type == .subtitle }
    }

    var videoStreams: [MediaStream]? {
        mediaStreams?.filter { $0.type == .video }
    }
}

// MARK: - Version labels

extension MediaSourceInfo {

    /// The source name on one line. Servers may decorate version names with
    /// several lines and invisible joiners, which compact menus truncate to
    /// the same leading text for every version.
    var versionTitle: String {
        guard let name else { return .emptyDash }

        let invisible: Set<Character> = ["\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}"]
        let lines = name
            .filter { !invisible.contains($0) }
            .split(whereSeparator: \.isNewline)
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter(\.isNotEmpty)

        return lines.isEmpty ? .emptyDash : lines.joined(separator: " · ")
    }

    /// Technical details that tell otherwise similarly named versions apart.
    var versionSummary: String? {
        var parts: [String] = []

        if let video = videoStreams?.first {
            if let height = video.height {
                parts.append("\(height)p")
            }
            if let codec = video.codec?.nilIfBlank {
                parts.append(codec.uppercased())
            }
        }

        if let audio = audioStreams?.first {
            let audioParts = [audio.codec?.nilIfBlank?.uppercased(), audio.channelLayout?.nilIfBlank]
                .compactMap(\.self)
            if audioParts.isNotEmpty {
                parts.append(audioParts.joined(separator: " "))
            }
        }

        if let size, size > 0 {
            parts.append(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
        }

        if let bitrate, bitrate > 0 {
            let megabits = (Double(bitrate) / 1_000_000).formatted(.number.precision(.fractionLength(1)))
            // swiftlint:disable:next hard_coded_display_string
            parts.append("\(megabits) Mbps")
        }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The summary, then the name, on separate lines for compact menus.
    var versionMenuTitle: String {
        [versionSummary, versionTitle].compactMap(\.self).joined(separator: "\n")
    }
}

extension MediaSourceInfo: @retroactive Transferable, TextTransferable {

    typealias Property = MediaStream.Property

    @ArrayBuilder<Property>
    var transferProperties: [Property] {
        if let value = path {
            (label: L10n.path, value: value)
        }

        if let value = container {
            (label: L10n.container, value: value)
        }

        if let value = size {
            (label: L10n.size, value: Int64(value).formatted(.byteCount(style: .binary)))
        }

        if let value = bitrate {
            (label: L10n.bitrate, value: value.formatted(.bitRate))
        }

        if let value = video3DFormat {
            (label: L10n.format3D, value: value.rawValue)
        }

        if let value = isoType {
            (label: L10n.isoType, value: value.rawValue)
        }

        if let value = timestamp {
            (label: L10n.timestamp, value: value.rawValue)
        }

        if let value = isRemote {
            (label: L10n.remote, value: value ? L10n.yes : L10n.no)
        }
    }

    public var transferTitle: String {
        displayTitle
    }

    public var transferBody: String {
        let properties = transferProperties
            .map { "\($0.label): \($0.value)" }
            .joined(separator: "\n")

        let source = [displayTitle, properties]
            .joined(separator: "\n\n")

        return ([source] + (mediaStreams ?? [])
            .map(\.transferBody))
            .joined(separator: "\n\n")
    }
}
