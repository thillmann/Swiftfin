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

        @ContentBuilder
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
            .onChange(of: viewState.overlayActions.map(\.focusID), initial: true) { oldIDs, _ in
                viewState.updateOverlayActionFocus(previousIDs: oldIDs)
            }
            // Fork: prompts stay visible with the controls, so hand focus to playback when they appear.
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

        @ContentBuilder
        private func buttons(axis: Axis) -> some View {
            let layout = axis == .horizontal
                ? AnyLayout(HStackLayout(spacing: viewLayout.isLarge ? 24 : 12))
                : AnyLayout(VStackLayout(alignment: .trailing, spacing: 12))

            layout {
                ForEach(viewState.overlayActions) { action in
                    OverlayActionButton(action: action)
                }
            }
        }
    }

    private struct OverlayActionButton: View {

        @Environment(ViewState.self)
        private var viewState

        @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.3)))
        private var dragOffset: CGFloat = 0

        @State
        private var dismissalOffset: CGFloat?

        let action: VideoPlayerOverlayAction

        @ContentBuilder
        var body: some View {
            let offset = dismissalOffset ?? dragOffset

            Button {
                viewState.performOverlayAction(action.id)
            } label: {
                // Fork: the tab-button style sizes the label itself, so upstream's
                // `playerButtonMetrics` padding (#2536) is not applied here.
                action.label
            }
            .overlayActionButtonStyle()
            .coordinatedFocus(action.focusID)
            .offset(x: offset)
            .opacity(1 - min(abs(offset) / 60, 1))
            #if os(iOS)
            .highPriorityGesture(
                DragGesture(minimumDistance: 10)
                    .updating($dragOffset) { value, offset, _ in
                        offset = value.translation.width
                    }
                    .onEnded { value in
                        let distance = value.predictedEndTranslation.width
                        if abs(distance) > 120 {
                            dismiss(offset: distance < 0 ? -60 : 60)
                        }
                    }
            )
            #else
            // Fork: while the controls are visible the prompts sit above them, so moves
            // navigate focus normally; dismissing by moving sideways only applies on its own.
            .onMoveCommand(perform: moveCommandAction)
            #endif
        }

        #if os(tvOS)
        private var moveCommandAction: ((MoveCommandDirection) -> Void)? {
            guard viewState.presentation == .hidden else { return nil }

            return { direction in
                switch direction {
                case .left: dismiss(offset: -60)
                case .right: dismiss(offset: 60)
                case .up, .down: viewState.showControls()
                default: break
                }
            }
        }
        #endif

        private func dismiss(offset: CGFloat) {
            withAnimation(.easeOut(duration: 0.25)) {
                dismissalOffset = offset
                viewState.dismissOverlayAction(action.id)
            }
        }
    }
}

private extension View {

    /// Fork: the player's own tab buttons (Info, Queue, …) in their selected state, so
    /// prompts like "Next episode" read as part of the player rather than a
    /// separate floating control.
    @ContentBuilder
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
