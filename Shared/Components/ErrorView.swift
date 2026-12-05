//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Get
import SwiftUI

struct ErrorView<ErrorType: Error>: View {

    @AdaptiveLayout
    private var viewLayout

    @AppTheme
    private var theme

    @Environment(\.refresh)
    private var refresh

    @InjectedObject(\.userSessionManager)
    private var userSessionManager

    @State
    private var isSelectingServer = false

    let error: ErrorType
    let allowsServerSelection: Bool

    init(error: ErrorType) {
        self.init(error: error, allowsServerSelection: false)
    }

    init(error: ErrorType, allowsServerSelection: Bool) {
        self.error = error
        self.allowsServerSelection = allowsServerSelection
    }

    private var networkFailure: NetworkFailure? {
        if let errorMessage = error as? ErrorMessage {
            return errorMessage.networkFailure
        }

        return error.networkFailure
    }

    private var canSignIn: Bool {
        guard let apiError = error as? APIError,
              case .unacceptableStatusCode(401) = apiError
        else { return false }

        return userSessionManager.currentSession != nil
    }

    private var systemImage: String {
        if networkFailure != nil {
            return "wifi.slash"
        }

        if let error = error as? SystemImageable {
            return error.systemImage
        } else {
            return "xmark.circle"
        }
    }

    private var title: String {
        networkFailure == nil ? error.localizedDescription : L10n.connectionFailed
    }

    private var recoverySuggestion: String? {
        if let networkFailure {
            return networkFailure.message
        }

        return (error as? LocalizedError)?.recoverySuggestion
    }

    @ContentBuilder
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: systemImage)
                .font(.system(size: viewLayout.value(standard: 72, large: 144), weight: .regular))
                .foregroundStyle(Color.red)
                .symbolRenderingMode(.monochrome)

            VStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                if let recoverySuggestion {
                    Text(recoverySuggestion)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                }
            }

            if canSignIn || refresh != nil {
                Button {
                    Task { @MainActor in
                        if canSignIn {
                            await userSessionManager.signOut(reason: .authenticationExpired)
                        } else if let refresh {
                            await refresh()
                        }
                    }
                } label: {
                    Text(canSignIn ? L10n.signIn : L10n.retry)
                        .frame(maxWidth: .infinity)
                }
                .fontWeight(.semibold)
                .backport
                .buttonStyle(.glassProminent.shadow(false))
                .tint(theme.accentColor)
                #if os(iOS)
                    .controlSize(.large)
                #endif
                    .frame(minHeight: viewLayout.controlHeight)
                    .frame(maxWidth: viewLayout.value(standard: 300, large: 600))
            }

            if allowsServerSelection, userSessionManager.currentSession != nil {
                Button {
                    isSelectingServer = true

                    Task { @MainActor in
                        await userSessionManager.signOut(reason: .explicit)
                        isSelectingServer = false
                    }
                } label: {
                    Text(L10n.selectServer)
                        .frame(maxWidth: .infinity)
                }
                .fontWeight(.semibold)
                .backport
                .buttonStyle(.glass)
                #if os(iOS)
                    .controlSize(.large)
                #endif
                    .frame(minHeight: viewLayout.controlHeight)
                    .frame(maxWidth: viewLayout.value(standard: 300, large: 600))
            }
        }
        .disabled(isSelectingServer)
        .frame(maxWidth: 600, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
        .focusSection()
        .edgePadding()
    }
}
