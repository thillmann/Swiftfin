//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import JellyfinAPI

// Fork: upstream replaced this with `pluralDisplayText: Text` (#2538). The fork's
// collection and person pages title their sections with a String, so the previous
// implementation is kept here unchanged.
extension BaseItemKind {

    var pluralDisplayTitle: String {
        switch self {
        case .aggregateFolder:
            L10n.aggregateFolders
        case .audio:
            L10n.audio
        case .audioBook:
            L10n.audioBooks
        case .basePluginFolder:
            L10n.basePluginFolders
        case .book:
            L10n.books
        case .boxSet:
            L10n.collections
        case .channel:
            L10n.channels
        case .channelFolderItem:
            L10n.channelFolderItems
        case .collectionFolder:
            L10n.collectionFolders
        case .episode:
            L10n.episodes
        case .folder:
            L10n.folders
        case .genre:
            L10n.genres
        case .manualPlaylistsFolder:
            L10n.manualPlaylistsFolders
        case .movie:
            L10n.movies
        case .liveTvChannel:
            L10n.liveTVChannels
        case .liveTvProgram:
            L10n.liveTVPrograms
        case .musicAlbum:
            L10n.albums
        case .musicArtist:
            L10n.artists
        case .musicGenre:
            L10n.genres
        case .musicVideo:
            L10n.musicVideos
        case .person:
            L10n.people
        case .photo:
            L10n.photos
        case .photoAlbum:
            L10n.photoAlbums
        case .playlist:
            L10n.playlists
        case .playlistsFolder:
            L10n.playlistsFolders
        case .program:
            L10n.programs
        case .recording:
            L10n.recordings
        case .season:
            L10n.seasons
        case .series:
            L10n.series
        case .studio:
            L10n.studios
        case .trailer:
            L10n.trailers
        case .tvChannel:
            L10n.tvChannels
        case .tvProgram:
            L10n.tvPrograms
        case .userRootFolder:
            L10n.userRootFolders
        case .userView:
            L10n.userViews
        case .video:
            L10n.videos
        case .year:
            L10n.years
        }
    }
}
