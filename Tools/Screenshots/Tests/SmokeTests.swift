//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import XCTest

/// Fork smoke tests: the main workflows on iOS and tvOS against the public
/// Jellyfin demo server (user `demo`, no password).
/// See `Documentation/simulator-smoke-tests.md`.
///
/// Tests run in name order and share the app's persisted session:
/// `test01` signs in, the rest reuse that session.
final class SmokeTests: XCTestCase {

    static let server = "https://demo.jellyfin.org/stable"
    static let username = "demo"
    static let movie = "Caminandes: Llama Drama"
    static let series = "Pioneer One"
    static let episode = "Earthfall"

    private var app: XCUIApplication!
    private var robot: Robot!

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Workflows

    @MainActor
    func test01_SignIn() {
        launchSignedIn()
        checkpoint("01 Home after sign-in")
    }

    @MainActor
    func test02_HomeLoads() {
        launchSignedIn()

        // Home shows its rows once loaded. Which items appear depends on the demo server's
        // shared watch history, so look for a section heading rather than a particular title.
        // On tvOS, Next Up hides when empty and the "Latest in" rows are lower in a lazy
        // stack, so the resume hero can be followed directly by "Recently Added".
        let sections = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@ OR label BEGINSWITH[c] %@",
            "Latest",
            L10n.nextUp,
            "Continue",
            L10n.recentlyAdded
        ))
        XCTAssertTrue(sections.firstMatch.waitForExistence(timeout: 30), "Home did not show any rows")
        checkpoint("02 Home loaded")
    }

    @MainActor
    func test03_MovieDetail() {
        launchSignedIn()
        selectTab(L10n.movies)
        checkpoint("03a Movies library")

        _ = robot.item(Self.movie)
        robot.waitFor(robot.buttons(containing: L10n.play).firstMatch, timeout: 30)
        checkpoint("03b Movie detail")
    }

    @MainActor
    func test04_SeriesAndEpisode() throws {
        launchSignedIn()
        selectTab(L10n.tvShowsCapitalized)
        checkpoint("04a TV Shows library")

        _ = robot.item(Self.series)
        robot.waitFor(robot.buttons(containing: L10n.play).firstMatch, timeout: 30)
        checkpoint("04b Series detail")

        // The rail opens on the demo user's next episode, which changes with shared watch history,
        // so select whichever episode is on screen.
        #if os(iOS)
        // The rail sits below the header: scroll until an episode label is fully on screen.
        var episode: XCUIElement?

        for _ in 0 ..< 4 {
            episode = app.staticTexts
                .matching(NSPredicate(format: "label BEGINSWITH %@", "Episode "))
                .allElementsBoundByIndex
                .first { !$0.frame.isEmpty && app.frame.insetBy(dx: 0, dy: 120).contains($0.frame) }

            if episode != nil {
                break
            }
            app.swipeUp()
        }

        try robot.tap(XCTUnwrap(episode, "No episode visible in the season rail"))
        #else
        robot.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Episode ")).firstMatch)
        #endif
        sleep(3)
        checkpoint("04c Episode selected")
    }

    @MainActor
    func test05_Search() {
        launchSignedIn()
        selectTab(L10n.search)
        checkpoint("05a Search tab")

        #if os(iOS)
        let field = app.searchFields.firstMatch
        robot.waitFor(field)
        field.tap()
        field.typeText("Caminandes")
        #else
        // tvOS opens Search with its on-screen keyboard focused and no search field exposed.
        for _ in 0 ..< 10 where robot.focusedLabel != "Keyboard" {
            if robot.focusedLabel == L10n.search {
                XCUIRemote.shared.press(.down)
            }

            sleep(1)
        }

        XCTAssertEqual(robot.focusedLabel, "Keyboard", "Search keyboard did not take focus")
        app.typeText("Caminandes")
        #endif

        let result = robot.buttons(containing: "Caminandes").firstMatch
        robot.waitFor(result, timeout: 30)
        checkpoint("05 Search results")
    }

    @MainActor
    func test06_Playback() {
        launchSignedIn()
        selectTab(L10n.movies)
        _ = robot.item(Self.movie)

        // "Play", "Resume" or "Play Again", depending on the demo user's shared history.
        let play = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", L10n.play, L10n.resume))
            .firstMatch
        robot.tap(robot.waitFor(play, timeout: 30))

        #if os(iOS)
        // The iPhone simulator can't render MPV video. Only check that the player opens and closes.
        let close = robot.waitFor(robot.button("closePlayerButton"), timeout: 30)
        sleep(5)
        checkpoint("06 Player open")

        if !close.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3)).tap()
            sleep(1)
        }

        close.tap()
        robot.waitFor(robot.buttons(containing: L10n.play).firstMatch, timeout: 15)
        #else
        // tvOS plays video in the simulator: check that the clock advances.
        // Playback can stall on its first load in the simulator (upstream's robot retries too),
        // so back out and start again up to twice.
        var samples = elapsedSamples(over: 45)

        for _ in 0 ..< 2 where !advanced(samples) {
            checkpoint("06 Stalled playback, retrying")
            XCUIRemote.shared.press(.menu)
            sleep(3)

            // Back on the detail page once the Play button is reachable again.
            for _ in 0 ..< 3 where !(play.exists && play.isHittable) {
                XCUIRemote.shared.press(.menu)
                sleep(3)
            }

            robot.tap(robot.waitFor(play, timeout: 15))
            samples = elapsedSamples(over: 10)
        }

        checkpoint("06 Player running")
        XCTAssertTrue(advanced(samples), "Playback clock did not advance: \(samples)")

        XCUIRemote.shared.press(.menu)
        sleep(2)

        if !robot.buttons(containing: L10n.play).firstMatch.exists {
            XCUIRemote.shared.press(.menu)
        }

        robot.waitFor(robot.buttons(containing: L10n.play).firstMatch, timeout: 15)
        #endif

        checkpoint("06 Back on detail after playback")
    }

    #if os(iOS)
    @MainActor
    func test07_Downloads() {
        launchSignedIn()
        selectTab(L10n.media)

        robot.tap(robot.largest(robot.buttons(labeled: L10n.downloaded)))
        robot.waitFor(app.navigationBars[L10n.downloads].firstMatch, timeout: 15)
        checkpoint("07 Downloads")
    }
    #endif

    @MainActor
    func test08_SettingsAndSwitchUser() {
        launchSignedIn()

        _ = robot.switchUser()
        let user = robot.buttons(containing: Self.username).firstMatch
        robot.waitFor(user, timeout: 20)
        checkpoint("08a User selection")

        robot.tap(user)
        robot.waitFor(robot.button(L10n.home), timeout: 30)
        checkpoint("08b Signed back in")
    }

    // MARK: - Helpers

    /// Launches the app and makes sure the demo user is signed in.
    @MainActor
    private func launchSignedIn() {
        app = XCUIApplication()
        robot = Robot(app: app)

        #if os(iOS)
        XCUIDevice.shared.orientation = .portrait
        #endif

        app.launch()

        let home = robot.button(L10n.home)
        let connect = robot.button(L10n.connect)
        let user = robot.buttons(containing: Self.username).firstMatch
        let deadline = Date().addingTimeInterval(30)

        while Date() < deadline {
            if home.exists {
                return
            }

            if connect.exists {
                robot.signIn(to: Self.server, username: Self.username)
                break
            }

            if user.exists {
                robot.tap(user)
                break
            }

            sleep(1)
        }

        robot.waitFor(home, timeout: 45)
    }

    @MainActor
    private func selectTab(_ name: String) {
        #if os(tvOS)
        let tabs = [L10n.home, L10n.tvShowsCapitalized, L10n.movies, L10n.search, L10n.media, L10n.settings]
        let tab = robot.button(name)

        robot.waitFor(tab)

        // Menu moves focus from the content up to the tab bar.
        for _ in 0 ..< 6 where !tabs.contains(robot.focusedLabel ?? "") {
            XCUIRemote.shared.press(.menu)
            sleep(2)
        }

        guard let target = tabs.firstIndex(of: name) else { return XCTFail("Unknown tab \(name)") }

        for _ in 0 ..< tabs.count where robot.focusedLabel != name {
            let current = tabs.firstIndex(of: robot.focusedLabel ?? "") ?? 0
            XCUIRemote.shared.press(target > current ? .right : .left)
            sleep(1)
        }

        XCTAssertEqual(robot.focusedLabel, name, "Could not focus the \(name) tab")
        XCUIRemote.shared.press(.select)
        #else
        let tab = app.tabBars.buttons[name].firstMatch
        robot.tap(tab.exists ? tab : robot.button(name))
        #endif

        sleep(2)
    }

    #if os(tvOS)
    /// Elapsed-time labels, one per second. Since upstream #2538 the label is the
    /// spoken runtime (for example "1 minute, 5 seconds"), not "1:05".
    @MainActor
    private func elapsedSamples(over seconds: Int) -> [String] {
        var samples: [String] = []

        for _ in 0 ..< seconds {
            if let label = robot.snapshotElements().first(where: { $0.identifier == "playbackElapsedTime" })?.label {
                samples.append(label)
            } else {
                // Controls hidden: bring them back without pausing.
                XCUIRemote.shared.press(.up)
            }

            sleep(1)
        }

        return samples
    }

    /// The clock advanced by at least two seconds: three or more distinct labels.
    private func advanced(_ samples: [String]) -> Bool {
        Set(samples.filter { !$0.isEmpty }).count >= 3
    }
    #endif

    @MainActor
    private func checkpoint(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
