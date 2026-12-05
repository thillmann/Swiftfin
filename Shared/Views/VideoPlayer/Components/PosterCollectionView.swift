//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CollectionHStack
import CollectionVGrid
import SwiftUI

extension VideoPlayer {

    struct PosterCollectionView<Data: RandomAccessCollection, Content: View>: PresentationView
        where Data.Element: Poster, Data.Index == Int
    {

        @Environment(VideoPlayer.ViewState.self)
        private var viewState

        @AdaptiveLayout
        private var viewLayout

        @State
        private var initialElementID: Data.Element.ID?

        private let data: Data
        private let currentElementID: Data.Element.ID?
        private let isCompact: Bool
        private let displayType: PosterDisplayType
        private let size: PosterDisplayType.Size
        private let action: (Data.Element) -> Void
        private let content: (Data.Element) -> Content

        init(
            data: Data,
            currentElementID: Data.Element.ID? = nil,
            isCompact: Bool,
            displayType: PosterDisplayType = .landscape,
            size: PosterDisplayType.Size = .small,
            action: @escaping (Data.Element) -> Void,
            @ViewBuilder content: @escaping (Data.Element) -> Content
        ) {
            self.data = data
            self.currentElementID = currentElementID
            self._initialElementID = State(initialValue: currentElementID)
            self.isCompact = isCompact
            self.displayType = displayType
            self.size = size
            self.action = action
            self.content = content
        }

        private func isCurrent(_ element: Data.Element) -> Bool {
            guard let currentElementID else { return false }

            return element.id == currentElementID
        }

        private func elementRow(_ element: Data.Element) -> some View {
            ListRow(insets: .init(horizontal: viewLayout.edgePadding)) {
                PosterImage(item: element, type: displayType, size: size)
                    .overlay { element.posterOverlay(for: displayType).posterStyle(displayType) }
                    .subtleShadow()
                    .hoverEffect(.highlight)
                    .frame(width: 110)
                    .padding(.vertical, 8)
            } content: {
                content(element)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } action: {
                action(element)
            }
            .environment(\.posterDisplayType, displayType)
            .isSelected(isCurrent(element))
            .accessibilityAddTraits(isCurrent(element) ? .isSelected : [])
        }

        private func elementButton(_ element: Data.Element) -> some View {
            PosterButton(item: element, displayType: displayType, size: size) { _ in
                action(element)
            }
            .isSelected(isCurrent(element))
            .accessibilityAddTraits(isCurrent(element) ? .isSelected : [])
        }

        var standardView: some View {
            CompactOrRegularView(isCompact: isCompact) {
                // A lazy stack instead of `CollectionVGrid`, whose proxy cannot scroll to an
                // item: the list opens at the current element, like the regular layout does.
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: viewLayout.itemSpacing) {
                            ForEach(data) { element in
                                elementRow(element)
                                    .id(element.id)
                            }
                        }
                    }
                    // Rows already inset their content horizontally and pad the poster
                    // by 8pt, so these margins line the first row up with the Info
                    // panel and the tab buttons. Margins (not padding) keep that gap
                    // when the list is scrolled to the current element.
                    .contentMargins(.top, viewLayout.edgePadding / 2, for: .scrollContent)
                    .contentMargins(.bottom, viewLayout.edgePadding, for: .scrollContent)
                    // Fade rows out under the tab buttons instead of cutting them off.
                    // At rest this covers only the empty top margin and row padding.
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                                .frame(height: viewLayout.edgePadding)

                            Color.black
                        }
                    }
                    .task {
                        // Wait a frame so the lazy rows exist before scrolling to one.
                        await Task.yield()
                        guard let initialElementID else { return }

                        proxy.scrollTo(initialElementID, anchor: .top)
                    }
                }
                .padding(.leading, viewState.supplementInsets.leading)
                .padding(.trailing, viewState.supplementInsets.trailing)
            } regularView: {
                CollectionHStack(
                    uniqueElements: data,
                    id: \.id,
                    layout: .minimumWidth(columnWidth: viewLayout.value(standard: 170, large: 300), rows: 1, columnFraction: 0.5),
                    content: elementButton
                )
                .initialElement(id: initialElementID)
                .clipsToBounds(false)
                .insets(EdgeInsets(
                    top: 0,
                    leading: max(viewState.supplementInsets.leading, viewLayout.edgePadding),
                    bottom: 0,
                    trailing: max(viewState.supplementInsets.trailing, viewLayout.edgePadding)
                ))
                .itemSpacing(viewLayout.itemSpacing)
                .scrollBehavior(.continuousLeadingEdge)
                #if os(iOS)
                    .contentInsetAdjustmentBehavior(.never)
                #endif
                    .focusSection()
            }
            .onChange(of: currentElementID) { _, newID in
                if initialElementID == nil {
                    initialElementID = newID
                }
            }
        }

        var largeView: some View {
            standardView
        }
    }
}

extension VideoPlayer.PosterCollectionView where Content == Data.Element.LabelBody {

    init(
        data: Data,
        currentElementID: Data.Element.ID? = nil,
        isCompact: Bool,
        displayType: PosterDisplayType = .landscape,
        size: PosterDisplayType.Size = .small,
        action: @escaping (Data.Element) -> Void
    ) {
        self.init(
            data: data,
            currentElementID: currentElementID,
            isCompact: isCompact,
            displayType: displayType,
            size: size,
            action: action,
            content: { $0.posterLabel }
        )
    }
}
