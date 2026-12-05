//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import UIKit

class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard DownloadManager.registerBackgroundSessionEvents(
            identifier: identifier,
            completionHandler: completionHandler
        ) else {
            completionHandler()
            return
        }

        _ = Container.shared.downloadManager()
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {

        guard UIDevice.isPhone else {
            return .allButUpsideDown
        }

        // Everything is portrait on iPhone except the video player. The player can be
        // presented over a sheet and is wrapped by its presentation transition, so
        // look for its container anywhere in the top-most presentation.
        var topPresented = window?.rootViewController?.presentedViewController
        while let next = topPresented?.presentedViewController, !next.isBeingDismissed {
            topPresented = next
        }

        if let topPresented, !topPresented.isBeingDismissed {
            if let playerContainer = topPresented.firstDescendant(ofType: VideoPlayer.UIContainerViewController.self) {
                return playerContainer.supportedInterfaceOrientations
            }

            if let preferencesHostingController = topPresented as? UIPreferencesHostingController {
                return preferencesHostingController.supportedInterfaceOrientations
            }
        }

        return .portrait
    }
}

private extension UIViewController {

    /// The first view controller of `type` in this controller's child hierarchy, including itself.
    func firstDescendant<T: UIViewController>(ofType type: T.Type) -> T? {
        if let match = self as? T {
            return match
        }

        for child in children {
            if let match = child.firstDescendant(ofType: type) {
                return match
            }
        }

        return nil
    }
}
