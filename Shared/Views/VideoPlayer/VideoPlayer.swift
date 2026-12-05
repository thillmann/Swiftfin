//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import SwiftUI

struct VideoPlayer: View {

    @Injected(\.mediaPlayerManager)
    private var mediaPlayerManager

    @Router
    private var router

    @State
    private var viewState: ViewState = .init()

    let mediaSession: MediaSession

    /// Downloads may need a different engine than the preference, without rewriting it.
    private var preferredPlayerType: MediaPlayerType {
        if let recordID = mediaSession.intent.configuration.offlineRecordID,
           let record = FactoryKit.Container.shared.downloadManager().record(id: recordID) {
            return record.preferredMediaPlayerType
        }

        return Defaults[.VideoPlayer.mediaPlayerType]
    }

    #if os(tvOS)
    private var isLoading: Bool {
        mediaSession.activity == .loading || mediaSession.activity == .buffering
    }
    #endif

    #if os(iOS)
    @ContentBuilder
    private var remotePlaybackBody: some View {
        VStack(spacing: 16) {
            Image(systemName: "tv")
                .font(.system(size: 56))

            // swiftlint:disable:next nested_l10n
            Text(L10n.castingTo(mediaSession.player?.displayTitle ?? L10n.unknown))
                .font(.title2)

            if mediaSession.state == .playback, !mediaSession.playbackState.isReady {
                Text(L10n.castConnectionSuspended)
                    .font(.callout)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }
    #endif

    @ContentBuilder
    var body: some View {
        Container(
            viewState: viewState,
            mediaSession: mediaSession,
            videoSize: { (mediaSession.player as? any VideoMediaPlayer)?.videoState.videoSize ?? .zero }
        ) { videoLayout in
            if let player = mediaSession.player as? any VideoMediaPlayer {
                return player.videoPlayerBody(layout: videoLayout)
                    .eraseToAnyView()
                    .accessibilityHidden(true)
                    .eraseToAnyView()
            }

            #if os(iOS)
            if mediaSession.isRemotePlayback {
                return remotePlaybackBody.eraseToAnyView()
            }
            #endif

            return Color.black.eraseToAnyView()
        } playbackControls: {
            PlaybackControls()
        }
        #if os(tvOS)
        .overlay {
                if isLoading {
                    LoadingIndicator()
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isLoading)
        #endif
        .onAppear {
            // PiP restoration can make the view appear again with playback still active.
            if mediaSession.player == nil, mediaSession.state != .stopped {
                mediaSession.attach(player: preferredPlayerType.makePlayer())
            }
        }
        .prefersStatusBarHidden(UIDevice.isPad || !viewState.isPresentingControls)
        .onChange(of: mediaSession.commandError, initial: true) { _, message in
            guard let message else { return }

            viewState.toastProxy.present(message, systemName: "exclamationmark.triangle")
        }
        .onReceive(mediaSession.playbackItem?.didSkipMediaSegment ?? .init()) { type in
            viewState.toastProxy.present(L10n.skippedSegment(type.displayTitle), systemName: "forward.end.fill")
        }
        .onChange(of: mediaPlayerManager.sleepTimer.deadline) { oldDeadline, newDeadline in
            guard Defaults[.VideoPlayer.sleepTimerAction] == .pause && newDeadline == nil,
                  let oldDeadline,
                  oldDeadline <= .now
            else { return }

            viewState.toastProxy.present(
                L10n.sleepTimer,
                systemName: VideoPlayerActionButton.sleepTimer.secondarySystemImage
            )
        }
        .preference(
            key: PresentationControllerShouldDismissPreferenceKey.self,
            value: viewState.presentationControllerShouldDismiss
        )
        .onChange(of: mediaSession.state, initial: true) { _, newState in
            if newState == .stopped, !viewState.isBeingDismissed {
                router.dismiss()
            }
        }
        .alert(
            L10n.error,
            isPresented: .constant(mediaSession.state == .error)
        ) {
            Button(L10n.retry) { mediaSession.retry() }

            Button(L10n.close, role: .cancel) {
                // Stopping dismisses the player through the state observer above;
                // dismissing here as well could also dismiss the presenting screen.
                mediaSession.stop()
            }
        } message: {
            Text(L10n.unableToLoadThisItem)
        }
        .colorScheme(.dark)
        .trackingFrame(for: .layoutContainer)
        .supportedOrientations(.all)
        .ignoresSafeArea()
        .persistentSystemOverlays(.hidden)
        .toolbar(.hidden, for: .navigationBar)
    }
}

#if os(tvOS)
private extension VideoPlayer {

    struct LoadingIndicator: View {

        @ContentBuilder
        var body: some View {
            ProgressView()
                .controlSize(.large)
                .tint(.white)
                .padding(36)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.black.opacity(0.65))
                }
                .shadow(color: Color.black.opacity(0.5), radius: 12, y: 6)
                .transition(.opacity)
                .accessibilityLabel(L10n.playerLoading)
        }
    }
}
#endif
