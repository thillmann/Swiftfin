//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI
import Transmission

// TODO: have full screen zoom presentation zoom from/to center
//       - probably need to make mock view with matching ids

struct PresentationControllerShouldDismissPreferenceKey: PreferenceKey {

    static let defaultValue: Bool = true

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue()
    }
}

struct NavigationInjectionView: View {

    @StateObject
    private var coordinator: NavigationCoordinator

    @State
    private var isPresentationInteractive: Bool = true

    private let content: AnyView
    private let usesNavigationStack: Bool

    /// - Parameter usesNavigationStack: `false` for content that brings its own
    ///   `NavigationStack`, such as a locally presented sheet. Routes presented from
    ///   it (sheets, the video player) then present from inside that content rather
    ///   than from the screen underneath, which UIKit would have to dismiss first.
    init(
        coordinator: @autoclosure @escaping () -> NavigationCoordinator,
        usesNavigationStack: Bool = true,
        @ContentBuilder content: @escaping () -> some View
    ) {
        _coordinator = StateObject(wrappedValue: coordinator())
        self.usesNavigationStack = usesNavigationStack
        self.content = AnyView(content())
    }

    @ContentBuilder
    private var stackContent: some View {
        if usesNavigationStack {
            NavigationStack(path: $coordinator.path) {
                content
                    .trackingFrame(for: .layoutContainer)
                    .navigationDestination(for: NavigationRoute.self) { route in
                        route.destination
                            .trackingFrame(for: .layoutContainer)
                            .removingViewContext(.isTabRoot)
                            .environment(
                                \.router,
                                .init(
                                    navigationCoordinator: coordinator,
                                    isRootOfPath: false
                                )
                            )
                    }
            }
            .trackingFrame(for: .navigationStack)
        } else {
            content
        }
    }

    @ContentBuilder
    var body: some View {
        stackContent
            .environment(
                \.router,
                .init(
                    navigationCoordinator: coordinator,
                    isRootOfPath: true
                )
            )
            .environmentObject(coordinator)
            #if os(tvOS)
            .fullScreenCover(
                item: $coordinator.presentedSheet
            ) {
                coordinator.presentedSheet = nil
            } content: { presentedRoute in
                NavigationInjectionView(coordinator: presentedRoute.coordinator) {
                    presentedRoute.route
                        .destination
                        .removingViewContext(.isTabRoot)
                }
                .transformEnvironment(\.frameForParentView) { $0[.tabView] = nil }
                .background(.regularMaterial)
            }
            .fullScreenCover(
                item: $coordinator.presentedFullScreen
            ) { presentedRoute in
                NavigationInjectionView(coordinator: presentedRoute.coordinator) {
                    presentedRoute.route
                        .destination
                        .removingViewContext(.isTabRoot)
                }
                .transformEnvironment(\.frameForParentView) { $0[.tabView] = nil }
            }
            #else
            .sheet(
                item: $coordinator.presentedSheet
            ) {
                coordinator.presentedSheet = nil
            } content: { presentedRoute in
                NavigationInjectionView(coordinator: presentedRoute.coordinator) {
                    presentedRoute.route
                        .destination
                        .removingViewContext(.isTabRoot)
                }
                // Sheets inherit the environment; their own `dismiss` applies here.
                .environment(\.dismissPresentedRoute, nil)
            }
            .presentation(
                $coordinator.presentedFullScreen,
                transition: .zoomIfAvailable(
                    .init(
                        dimmingVisualEffect: .systemThickMaterialDark,
                        prefersScalePresentingView: false
                    ),
                    options: .init(
                        isInteractive: isPresentationInteractive,
                        modalPresentationCapturesStatusBarAppearance: true,
                        preferredPresentationSafeAreaInsets: .zero,
                    ),
                    otherwise: .slide(
                        .init(edge: .bottom),
                        options: .init(
                            isInteractive: isPresentationInteractive,
                            modalPresentationCapturesStatusBarAppearance: true
                        )
                    )
                )
            ) { presentedRouteBinding in
                PreferencesView {
                    NavigationInjectionView(coordinator: presentedRouteBinding.wrappedValue.coordinator) {
                        presentedRouteBinding.wrappedValue
                            .route
                            .destination
                            .removingViewContext(.isTabRoot)
                            .onPreferenceChange(PresentationControllerShouldDismissPreferenceKey.self) { newValue in
                                isPresentationInteractive = newValue
                            }
                    }
                    .environment(\.dismissPresentedRoute) { [coordinator] in
                        withAnimation {
                            coordinator.presentedFullScreen = nil
                        }
                    }
                }
                .background(.black)
            }
            #endif
    }
}
