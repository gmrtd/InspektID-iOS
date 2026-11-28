//
//  AppAnalytics.swift
//  InspektID
//

import Foundation
import FirebaseAnalytics
import FirebaseCore
import FirebaseCrashlytics

/// Firebase is optional. It's configured only when a `GoogleService-Info.plist`
/// is bundled with the app (official builds). Builds without one, such as a clone
/// of the public repository, run with analytics and crash reporting switched off.
///
/// When it is configured, the user can turn collection off in Settings
/// ("Share Usage Data"), which stops both Analytics and Crashlytics.
enum AppAnalytics {
    private static let collectionEnabledKey = "shareUsageDataEnabled"

    /// Whether Firebase is configured in this build.
    static var isAvailable: Bool {
        Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }

    /// Configures Firebase if `GoogleService-Info.plist` is in the app bundle, applying
    /// the user's "Share Usage Data" choice. Call once at launch.
    static func configureIfAvailable() {
        guard isAvailable else { return }
        FirebaseApp.configure()
        applyCollectionSetting()
    }

    /// The user's "Share Usage Data" choice. On unless they've turned it off.
    static var isCollectionEnabled: Bool {
        get {
            guard UserDefaults.standard.object(forKey: collectionEnabledKey) != nil else { return true }
            return UserDefaults.standard.bool(forKey: collectionEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: collectionEnabledKey)
            applyCollectionSetting()
        }
    }

    /// Logs an analytics event, or does nothing when Firebase isn't configured or the
    /// user has turned usage data off.
    static func log(_ name: String, _ parameters: [String: Any]? = nil) {
        guard FirebaseApp.app() != nil, isCollectionEnabled else { return }
        Analytics.logEvent(name, parameters: parameters)
    }

    private static func applyCollectionSetting() {
        guard FirebaseApp.app() != nil else { return }
        let enabled = isCollectionEnabled
        Analytics.setAnalyticsCollectionEnabled(enabled)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(enabled)
    }
}
