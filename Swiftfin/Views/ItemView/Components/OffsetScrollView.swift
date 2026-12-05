//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

// TODO: given height or height ratio options

// The fading values just "feel right" and is the same for iOS and iPadOS.
// Adjust if necessary or if a more concrete design comes along.

extension PlatformItemView {

    struct OffsetScrollView<Header: View, Overlay: View, Content: View>: View {

        @State
        private var scrollViewOffset: CGFloat = 0
        @State
        private var size: CGSize = .zero
        @State
        private var safeAreaInsets: EdgeInsets = .zero

        private let header: Header
        private let overlay: Overlay
        private let content: Content
        private let heightRatio: CGFloat
        private let portraitHeightRatio: CGFloat?

        init(
            heightRatio: CGFloat = 0,
            portraitHeightRatio: CGFloat? = nil,
            @ContentBuilder header: @escaping () -> Header,
            @ContentBuilder overlay: @escaping () -> Overlay,
            @ContentBuilder content: @escaping () -> Content
        ) {
            self.header = header()
            self.overlay = overlay()
            self.content = content()
            self.heightRatio = clamp(heightRatio, min: 0, max: 1)
            self.portraitHeightRatio = portraitHeightRatio.map { clamp($0, min: 0, max: 1) }
        }

        private var headerOpacity: CGFloat {
            let headerHeight = headerHeight
            let start = headerHeight - safeAreaInsets.top - 90
            let end = headerHeight - safeAreaInsets.top - 40
            let diff = end - start
            return clamp((scrollViewOffset - start) / diff, min: 0, max: 1)
        }

        private var headerHeight: CGFloat {
            let activeRatio = if size.isPortrait, let portraitHeightRatio {
                portraitHeightRatio
            } else {
                heightRatio
            }

            return (size.height + safeAreaInsets.vertical) * activeRatio
        }

        @ContentBuilder
        var body: some View {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    AlternateLayoutView {
                        Color.clear
                            .frame(height: headerHeight, alignment: .bottom)
                    } content: {
                        overlay
                            .frame(height: headerHeight, alignment: .bottom)
                    }
                    .overlay {
                        Color.systemBackground
                            .opacity(headerOpacity)
                    }

                    content
                }
            }
            .edgesIgnoringSafeArea(.top)
            .trackingSize($size, $safeAreaInsets)
            .scrollViewOffset($scrollViewOffset)
            .backport
            .scrollEdgeEffectHidden(for: .top)
            .navigationBarOffset(
                $scrollViewOffset,
                start: headerHeight - safeAreaInsets.top - 45,
                end: headerHeight - safeAreaInsets.top - 5
            )
            .backgroundParallaxHeader(
                $scrollViewOffset,
                height: headerHeight,
                multiplier: 0.3
            ) {
                header
                    .frame(height: headerHeight)
            }
        }
    }
}
