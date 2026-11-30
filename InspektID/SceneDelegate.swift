//
//  SceneDelegate.swift
//  InspektID
//
//  Created by Oscar Sanderson on 11/3/25.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var appCoordinator: AppCoordinator!

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = (scene as? UIWindowScene) else { return }
        
        let window = UIWindow(windowScene: ws)
        let nav = UINavigationController()
        
        nav.navigationBar.prefersLargeTitles = true
        
        let home = HomeViewController()
        let coordinator = AppCoordinator(nav: nav)
        
        home.onStartPassportFlow = { [weak coordinator] in coordinator?.startPassportFlow() }
        #if targetEnvironment(simulator)
        home.onTrySample = { [weak coordinator] in
            coordinator?.showSampleDocument(source: "simulator_home", saveToHistory: true)
        }
        #endif
        home.onShowHistory  = { [weak coordinator] in coordinator?.showHistory() }
        home.onShowSettings = { [weak coordinator] in coordinator?.showSettings() }
        
        nav.viewControllers = [home]
        window.rootViewController = nav
        window.makeKeyAndVisible()
        self.window = window
        self.appCoordinator = coordinator

        // Cold launch via "Open in Inspekt.ID" (Files, AirDrop, Share Sheet).
        if let url = connectionOptions.urlContexts.first?.url {
            coordinator.confirmImportDocument(from: url)
        }

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ShowSampleDocument") {
            coordinator.showSampleDocument(source: "launch_argument", saveToHistory: true)
        }
        #endif
    }

    // MARK: - App switcher privacy

    // iOS snapshots the screen for the app switcher after the app enters the background,
    // and keeps the image on disk. Document screens show a face photo, name and document
    // number, so cover the window while the app is in the background. (Not on resign
    // active: the NFC reader sheet also makes the app inactive, and the scan screen must
    // stay visible behind it.)
    private var privacyCover: UIView?

    func sceneDidEnterBackground(_ scene: UIScene) {
        guard let window, privacyCover == nil else { return }
        let cover = UIView(frame: window.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = .systemBackground
        let label = UILabel()
        label.text = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        label.font = .systemFont(ofSize: 34, weight: .bold)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
        ])
        window.addSubview(cover)
        privacyCover = cover
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        privacyCover?.removeFromSuperview()
        privacyCover = nil
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        // Warm launch via "Open in Inspekt.ID" while the app is already running.
        guard let url = URLContexts.first?.url else { return }
        appCoordinator.confirmImportDocument(from: url)
    }
}
