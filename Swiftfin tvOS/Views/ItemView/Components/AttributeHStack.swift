//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

extension PlatformItemView {

    struct AttributesHStack: View {

        let attributes: [ItemViewAttribute]

        @ObservedObject
        var viewModel: ItemViewModel

        var alignment: HorizontalAlignment = .center
        var flowDirection: FlowLayout.Direction = .up

        @ContentBuilder
        var body: some View {
            if attributes.isNotEmpty {
                FlowLayout(
                    alignment: alignment,
                    direction: flowDirection,
                    spacing: 20
                ) {
                    ForEach(attributes, id: \.self) { attribute in
                        switch attribute {
                        case .ratingCritics: CriticRating()
                        case .ratingCommunity: CommunityRating()
                        case .ratingOfficial: OfficialRating()
                        case .videoQuality: VideoQuality()
                        case .audioChannels: AudioChannels()
                        case .subtitles: Subtitles()
                        }
                    }
                }
                .foregroundStyle(Color(UIColor.darkGray))
                .lineLimit(1)
            }
        }

        @ContentBuilder
        private func CriticRating() -> some View {
            if let criticRating = viewModel.item.criticRating {
                AttributeBadge(
                    style: .outline,
                    // swiftlint:disable:next hard_coded_display_string
                    title: Text("\(criticRating, specifier: "%.0f")")
                ) {
                    if criticRating >= 60 {
                        Image(.tomatoFresh)
                            .symbolRenderingMode(.hierarchical)
                    } else {
                        Image(.tomatoRotten)
                    }
                }
            }
        }

        @ContentBuilder
        private func CommunityRating() -> some View {
            if let communityRating = viewModel.item.communityRating {
                AttributeBadge(
                    style: .outline,
                    // swiftlint:disable:next hard_coded_display_string
                    title: Text("\(communityRating, specifier: "%.01f")"),
                    systemName: "star.fill"
                )
            }
        }

        @ContentBuilder
        private func OfficialRating() -> some View {
            if let officialRating = viewModel.item.officialRating {
                AttributeBadge(
                    style: .outline,
                    title: officialRating
                )
            }
        }

        @ContentBuilder
        private func VideoQuality() -> some View {
            if let mediaStreams = viewModel.selectedMediaSource?.mediaStreams {
                if mediaStreams.has4KVideo {
                    AttributeBadge(
                        style: .fill,
                        title: "4K"
                    )
                } else if mediaStreams.hasHDVideo {
                    AttributeBadge(
                        style: .fill,
                        title: "HD"
                    )
                }
                if mediaStreams.hasDolbyVision {
                    AttributeBadge(
                        style: .fill,
                        title: "DV"
                    )
                }
                if mediaStreams.hasHDRVideo {
                    AttributeBadge(
                        style: .fill,
                        title: "HDR"
                    )
                }
            }
        }

        @ContentBuilder
        private func AudioChannels() -> some View {
            if let mediaStreams = viewModel.selectedMediaSource?.mediaStreams {
                if mediaStreams.has51AudioChannelLayout {
                    AttributeBadge(
                        style: .fill,
                        title: "5.1"
                    )
                }
                if mediaStreams.has71AudioChannelLayout {
                    AttributeBadge(
                        style: .fill,
                        title: "7.1"
                    )
                }
            }
        }

        @ContentBuilder
        private func Subtitles() -> some View {
            if let mediaStreams = viewModel.selectedMediaSource?.mediaStreams,
               mediaStreams.hasSubtitles {
                AttributeBadge(
                    style: .outline,
                    title: "CC"
                )
            }
        }
    }
}

#if DEBUG
@MainActor
private func makeAttributeHStackPreviewViewModel() -> ItemViewModel {
    var item = BaseItemDto(
        id: "preview-item",
        name: "Preview Movie",
        type: .movie
    )
    item.criticRating = 86
    item.communityRating = 7.8
    item.officialRating = "PG-13"

    let mediaStreams: [MediaStream] = [
        .init(
            type: .video,
            videoRangeType: .doviWithHDR10,
            width: 3840
        ),
        .init(
            channelLayout: "7.1",
            type: .audio
        ),
        .init(type: .subtitle),
    ]
    let mediaSource = MediaSourceInfo(
        id: "preview-media-source",
        mediaStreams: mediaStreams
    )

    let viewModel = ItemViewModel(item: item)
    viewModel.send(.selectMediaSource(mediaSource))

    return viewModel
}

#Preview("Attributes", traits: .sizeThatFitsLayout) {
    PlatformItemView.AttributesHStack(
        attributes: [
            .ratingCritics,
            .ratingCommunity,
            .ratingOfficial,
            .videoQuality,
            .audioChannels,
            .subtitles,
        ],
        viewModel: makeAttributeHStackPreviewViewModel(),
        alignment: .leading
    )
    .padding()
    .background(Color.black)
}
#endif
