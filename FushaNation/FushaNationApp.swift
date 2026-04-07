//
//  FushaNationApp.swift
//  FushaNation
//
//  Created by Nabeel Khan on 3/23/26.
//

import SwiftUI
import UIKit
import PostHog

enum PostHogEnv: String {
    case projectToken = "POSTHOG_PROJECT_TOKEN"
    case host = "POSTHOG_HOST"

    var value: String {
        guard let value = ProcessInfo.processInfo.environment[rawValue] else {
            fatalError("Set \(rawValue) in the Xcode scheme environment variables.")
        }
        return value
    }
}

@main
struct FushaNationApp: App {
    @StateObject private var appSettings = AppSettings()
    @StateObject private var subscriptionStore = SubscriptionStore()
    @StateObject private var bookmarksStore = LocalBookmarksStore()

    init() {
        ArabicTypography.ensureRegistered()

        guard !XcodeHostEnvironment.isSwiftUIPreviewHost else { return }

        let config = PostHogConfig(apiKey: PostHogEnv.projectToken.value, host: PostHogEnv.host.value)
        config.captureApplicationLifecycleEvents = true
        PostHogSDK.shared.setup(config)

        let softRose = UIColor(red: 248 / 255, green: 230 / 255, blue: 235 / 255, alpha: 1)
        let titleColor = UIColor(white: 0.12, alpha: 1)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = softRose
        appearance.shadowColor = UIColor(white: 0, alpha: 0.06)
        appearance.titleTextAttributes = [.foregroundColor: titleColor]
        appearance.largeTitleTextAttributes = [.foregroundColor: titleColor]

        let navBar = UINavigationBar.appearance()
        navBar.standardAppearance = appearance
        navBar.compactAppearance = appearance
        navBar.scrollEdgeAppearance = appearance
        navBar.tintColor = UIColor(white: 0.2, alpha: 1)

        UITableView.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ContentView()
            }
            .tint(AppTheme.accentBlue)
            .environmentObject(appSettings)
            .environmentObject(subscriptionStore)
            .environmentObject(bookmarksStore)
        }
    }
}
