//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Foundation
import SwiftUI

struct PlatformAnyPoster: PlatformPoster {

    let _poster: any PlatformPoster

    private let _withLandscapeImages: ((CGFloat?, Int?) -> [ImageSource])?

    init(
        _ poster: any PlatformPoster,
        _withLandscapeImages: ((CGFloat?, Int?) -> [ImageSource])? = nil
    ) {
        self._poster = poster
        self._withLandscapeImages = _withLandscapeImages
    }

    var preferredPosterDisplayType: PosterDisplayType {
        _poster.preferredPosterDisplayType
    }

    var displayText: Text {
        _poster.displayText
    }

    var displayTitle: String {
        _poster.displayTitle
    }

    var unwrappedIDHashOrZero: Int {
        _poster.unwrappedIDHashOrZero
    }

    var subtitle: String? {
        _poster.subtitle
    }

    var systemImage: String {
        _poster.systemImage
    }

    var id: Int {
        AnyHashable(_poster).hashValue
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(_poster.unwrappedIDHashOrZero)
        hasher.combine(_poster.displayTitle)
        hasher.combine(_poster.subtitle)
        hasher.combine(_poster.systemImage)
    }

    var showTitle: Bool {
        _poster.showTitle
    }

    func portraitImageSources(maxWidth: CGFloat?, quality: Int?) -> [ImageSource] {
        _poster.portraitImageSources(maxWidth: maxWidth, quality: quality)
    }

    func landscapeImageSources(maxWidth: CGFloat?, quality: Int?) -> [ImageSource] {
        if let _withLandscapeImages {
            _withLandscapeImages(maxWidth, quality)
        } else {
            _poster.landscapeImageSources(maxWidth: maxWidth, quality: quality)
        }
    }

    func cinematicImageSources(maxWidth: CGFloat?, quality: Int?) -> [ImageSource] {
        _poster.cinematicImageSources(maxWidth: maxWidth, quality: quality)
    }

    func squareImageSources(maxWidth: CGFloat?, quality: Int?) -> [ImageSource] {
        _poster.squareImageSources(maxWidth: maxWidth, quality: quality)
    }

    @ContentBuilder
    func transform(image: Image) -> some View {
        _poster.transform(image: image)
            .eraseToAnyView()
    }

    static func == (lhs: PlatformAnyPoster, rhs: PlatformAnyPoster) -> Bool {
        lhs.id == rhs.id
    }
}
