//
//  AppDelegate.swift
//  InspektID
//
//  Created by Oscar Sanderson on 11/3/25.
//

import UIKit
import GmrtdKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        ScanHistoryStore.shared.load()
        TemporaryFiles.removeLegacyExports()
        AppAnalytics.configureIfAvailable()
        CscaTrustStore.shared.preload()
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

}

// MARK: - CSCA Trust Store

final class CscaTrustStore {
    static let shared = CscaTrustStore()

    func preload() {
        DispatchQueue.global(qos: .utility).async {
            do {
                try CscaCertPool.preload()
            } catch {
                #if DEBUG
                print("CSCA cert pool load error: \(error)")
                #endif
            }
        }
    }
}
