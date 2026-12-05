//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

enum HeroScrollPresentation: Hashable {

    case hero
    case belowHero
}

/// A request to scroll to one of the hero positions. Each request is new, so asking
/// for the same position again scrolls again.
struct HeroScrollRequest: Equatable {

    let target: HeroScrollPresentation
    let id = UUID()
}

struct HeroScrollView<Content: View>: View {

    private let scrollRequest: HeroScrollRequest?
    private let heroAnchor: UnitPoint
    private let belowHeroAnchor: UnitPoint
    private let content: Content

    init(
        scrollRequest: HeroScrollRequest?,
        heroAnchor: UnitPoint = .top,
        belowHeroAnchor: UnitPoint = .top,
        @ContentBuilder content: () -> Content
    ) {
        self.scrollRequest = scrollRequest
        self.heroAnchor = heroAnchor
        self.belowHeroAnchor = belowHeroAnchor
        self.content = content()
    }

    @ContentBuilder
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                content
            }
            .onChange(of: scrollRequest) { _, request in
                guard let request else { return }

                withAnimation(.easeOut(duration: 0.6)) {
                    proxy.scrollTo(request.target, anchor: anchor(for: request.target))
                }
            }
        }
    }

    private func anchor(for presentation: HeroScrollPresentation) -> UnitPoint {
        switch presentation {
        case .hero:
            heroAnchor
        case .belowHero:
            belowHeroAnchor
        }
    }
}
