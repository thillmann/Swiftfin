//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

extension VideoPlayer {

    struct OverlayActions: View {

        @AdaptiveLayout
        private var viewLayout

        @Environment(ViewState.self)
        private var viewState

        @FocusState
        private var focusedAction: String?

        private var actions: [ViewState.OverlayAction] {
            viewState.visibleElements.contains(.overlayActions) ? viewState.overlayActions : []
        }

        var body: some View {
            ViewThatFits(in: .horizontal) {
                buttons(axis: .horizontal)
                #if os(tvOS)
                ScrollView(.horizontal) {
                    buttons(axis: .horizontal)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .fixedSize(horizontal: false, vertical: true)
                #else
                buttons(axis: .vertical)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            #if os(tvOS)
                .focusSection()
                .onMoveCommand { direction in
                    if viewState.presentation == .hidden, direction == .up || direction == .down {
                        viewState.showControls()
                    }
                }
                .onChange(of: actions.map(\.id), initial: true) { oldIDs, _ in
                    viewState.updateOverlayActionFocus(previousIDs: oldIDs)
                }
                .onChange(of: viewState.presentation) {
                    viewState.updateOverlayActionFocus()
                }
                .onChange(of: viewState.isPresentingCloseConfirmation) {
                    if !viewState.isPresentingCloseConfirmation {
                        viewState.updateOverlayActionFocus()
                    }
                }
            #endif
        }

        private func buttons(axis: Axis) -> some View {
            let layout = axis == .horizontal
                ? AnyLayout(HStackLayout(spacing: viewLayout.isLarge ? 24 : 12))
                : AnyLayout(VStackLayout(alignment: .trailing, spacing: 12))

            return layout {
                ForEach(actions) { action in
                    Button {
                        viewState.performOverlayAction(action.id)
                    } label: {
                        if let systemImage = action.button.systemImage {
                            Label(action.button.title, systemImage: systemImage)
                        } else {
                            Text(action.button.title)
                        }
                    }
                    .overlayActionButtonStyle()
                    .coordinatedFocus(action.id.focusID, selection: $focusedAction)
                }
            }
        }
    }
}

private extension View {

    /// The player's own tab buttons (Info, Queue, …) in their selected state, so
    /// prompts like "Next episode" read as part of the player rather than a
    /// separate floating control.
    @ViewBuilder
    func overlayActionButtonStyle() -> some View {
        #if os(tvOS)
        buttonStyle(VideoPlayer.UIContainerViewController.SupplementContainerView.SupplementTitleButtonStyle())
            .isSelected(true)
        #else
        buttonStyle(.capsule)
            .controlSize(.large)
            .foregroundStyle(.white)
            .isSelected(true)
        #endif
    }
}
