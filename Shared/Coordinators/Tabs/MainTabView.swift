//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Foundation
import JellyfinAPI
import SwiftUI
@_spi(Advanced) import SwiftUIIntrospect

// TODO: move popup to router
//       - or, make tab view environment object

// TODO: fix weird tvOS icon rendering
struct MainTabView: View {

    #if os(iOS)
    @MainActor
    final class SearchQueryState: ObservableObject {

        @Published
        var query = ""
    }
    #endif

    @InjectedObject(\.userSessionManager)
    private var userSessionManager

    #if os(tvOS)
    @AppTheme
    private var theme

    @StateObject
    private var tabBarTint = TabBarTint()

    @ObservedObject
    private var topShelfDeepLinkStore = TopShelfDeepLinkStore.shared
    #endif

    #if os(iOS)
    @StateObject
    private var tabCoordinator = TabCoordinator {
        TabItem.home
        TabItem.library(
            id: "tv-shows",
            title: L10n.tvShowsCapitalized,
            systemName: "tv",
            filters: .init(itemTypes: [.series]),
            showsGenreFilter: true
        )
        TabItem.library(
            id: "movies",
            title: L10n.movies,
            systemName: "film",
            filters: .init(itemTypes: [.movie]),
            showsGenreFilter: true
        )
        TabItem.media
        TabItem.search
    }

    @StateObject
    private var searchQueryState = SearchQueryState()
    #else
    @StateObject
    private var tabCoordinator = TabCoordinator {
        TabItem.home
        TabItem.library(
            title: L10n.tvShowsCapitalized,
            systemName: "tv",
            filters: .init(itemTypes: [.series])
        )
        TabItem.library(
            title: L10n.movies,
            systemName: "film",
            filters: .init(itemTypes: [.movie])
        )
        TabItem.search
        TabItem.media
        TabItem.settings
    }
    #endif

    private func routePendingDeepLink() {
        guard let deepLink = userSessionManager.consumePendingDeepLink() else { return }

        Task { @MainActor in
            let route = deepLink.route()
            await tabCoordinator.route(to: route)
        }
    }

    @ContentBuilder
    private func tabContent(for id: String) -> some View {
        if let tab = tabCoordinator.tabs.first(where: { $0.item.id == id }) {
            NavigationInjectionView(
                coordinator: tab.coordinator
            ) {
                tab.item
                    .content
                    .withViewContext(.isTabRoot)
            }
            .environmentObject(tabCoordinator)
            #if os(iOS)
            .environmentObject(searchQueryState)
            #endif
            .environment(\.tabItemSelected, tab.publisher)
        }
    }

    @ContentBuilder
    private var legacyTabView: some View {
        TabView(selection: $tabCoordinator.selectedTabID) {
            ForEach(tabCoordinator.tabs, id: \.item.id) { tab in
                tabContent(for: tab.item.id)
                    .tabItem {
                        Label(
                            tab.item,
                            systemImage: tab.item.systemImage
                        )
                        .labelStyle(tab.item.labelStyle)
                        .symbolRenderingMode(.monochrome)
                        .eraseToAnyView()
                    }
                    .tag(tab.item.id)
            }
        }
        #if os(tvOS)
        .introspect(.tabView, on: .tvOS(.v26...)) { tabBarController in
                tabBarTint.apply(UIColor(theme.accentColor), to: tabBarController.tabBar)
            }
        #endif
    }

    #if os(iOS)
    @ContentBuilder
    @available(iOS 26.0, *)
    private var nativeTabView: some View {
        TabView(selection: $tabCoordinator.selectedTabID) {
            if UIDevice.isPad {
                Tab(L10n.home, systemImage: "house", value: "home") {
                    tabContent(for: "home")
                }

                Tab(L10n.movies, systemImage: "film", value: "movies") {
                    tabContent(for: "movies")
                }

                Tab(L10n.tvShowsCapitalized, systemImage: "tv", value: "tv-shows") {
                    tabContent(for: "tv-shows")
                }

                Tab(L10n.media, systemImage: "rectangle.stack.fill", value: "media") {
                    tabContent(for: "media")
                }

                Tab(value: "search", role: .search) {
                    tabContent(for: "search")
                }
            } else {
                TabSection {
                    Tab(L10n.home, systemImage: "house", value: "home") {
                        tabContent(for: "home")
                    }

                    Tab(L10n.tvShowsCapitalized, systemImage: "tv", value: "tv-shows") {
                        tabContent(for: "tv-shows")
                    }

                    Tab(L10n.movies, systemImage: "film", value: "movies") {
                        tabContent(for: "movies")
                    }

                    Tab(L10n.media, systemImage: "rectangle.stack.fill", value: "media") {
                        tabContent(for: "media")
                    }
                }

                Tab(value: "search", role: .search) {
                    tabContent(for: "search")
                }
            }
        }
        .if(!UIDevice.isPad) { tabView in
            NativeSearchTabView(searchQueryState: searchQueryState) {
                tabView
            }
        }
    }
    #endif

    @ContentBuilder
    private var selectedTabView: some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            nativeTabView
        } else {
            legacyTabView
        }
        #else
        legacyTabView
        #endif
    }

    @ContentBuilder
    var body: some View {
        selectedTabView
            .onAppear {
                routePendingDeepLink()
            }
            .onReceive(userSessionManager.$pendingDeepLink.compactMap(\.self)) { _ in
                routePendingDeepLink()
            }
            #if os(tvOS)
            .task(id: topShelfDeepLinkStore.pendingURL) {
                await processTopShelfDeepLink()
            }
            #endif
    }

    #if os(tvOS)
    @MainActor
    private func processTopShelfDeepLink() async {
        guard let url = topShelfDeepLinkStore.pendingURL,
              let destination = topShelfDeepLinkStore.destination(for: url)
        else {
            return
        }

        defer {
            topShelfDeepLinkStore.consume(url)
        }

        guard let userSession = Container.shared.currentUserSession(),
              userSession.user.id == destination.userID
        else {
            return
        }

        let request = Paths.getItem(
            itemID: destination.itemID,
            userID: userSession.user.id
        )

        guard let response = try? await userSession.client.send(request),
              let homeTab = tabCoordinator.tabs.first(where: { $0.item.id == TabItem.home.id })
        else {
            return
        }

        tabCoordinator.selectedTabID = homeTab.item.id

        switch destination.action {
        case .display:
            homeTab.coordinator.push(.item(item: response.value))
        case .play:
            PlayMediaAction { homeTab.coordinator.push($0) }(item: response.value)
        }
    }
    #endif
}

#if os(tvOS)
/// Keeps the selected tab in the accent color.
///
/// SwiftUI clears the tab bar's tint when a tab's scroll view changes size,
/// which turns the selected tab white. UIKit also leaves the previous tint
/// on the selected tab's icon when the tint changes.
@MainActor
private final class TabBarTint: ObservableObject {

    private var color: UIColor?
    private var isUpdating = false
    private var observation: NSKeyValueObservation?
    private weak var tabBar: UITabBar?

    func apply(_ color: UIColor, to tabBar: UITabBar) {
        self.color = color

        if self.tabBar !== tabBar {
            self.tabBar = tabBar
            observation = tabBar.observe(\.tintColor) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.update()
                }
            }
        }

        update()
    }

    private func update() {
        guard !isUpdating, let color, let tabBar else { return }

        isUpdating = true
        defer { isUpdating = false }

        if tabBar.tintColor != color {
            tabBar.tintColor = color
        }

        matchIconsToTitles(in: tabBar)
    }

    /// Titles always have the correct color, including while focused.
    private func matchIconsToTitles(in view: UIView) {
        if let title = view.subviews.compactMap({ $0 as? UILabel }).first,
           let icon = view.subviews.compactMap({ $0 as? UIImageView }).first {
            icon.tintColor = title.textColor
        }

        view.subviews.forEach(matchIconsToTitles)
    }
}
#endif

#if os(iOS)
@available(iOS 26.0, *)
private struct NativeSearchTabView<Content: View>: View {

    @ObservedObject
    private var searchQueryState: MainTabView.SearchQueryState

    @FocusState
    private var isSearchFocused: Bool

    private let content: Content

    init(
        searchQueryState: MainTabView.SearchQueryState,
        @ContentBuilder content: () -> Content
    ) {
        self.searchQueryState = searchQueryState
        self.content = content()
    }

    @ContentBuilder
    var body: some View {
        content
            .searchable(text: $searchQueryState.query, prompt: L10n.search)
            .tabViewSearchActivation(.searchTabSelection)
            .searchFocused($isSearchFocused)
            .onSubmit(of: .search) {
                isSearchFocused = false
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button(L10n.done) {
                        isSearchFocused = false
                    }
                }
            }
    }
}
#endif
