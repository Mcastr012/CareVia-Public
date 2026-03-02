//
//  CareViaApp.swift
//  CareVia
//
//  Created by Marco Castro on 2/24/26.
//

import SwiftUI
import FirebaseCore
import UserNotifications
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

@main
struct CareViaApp: App {
    private let notificationDelegate = CareViaNotificationDelegate()

    init() {
        FirebaseApp.configure()
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.light)
                .onOpenURL { url in
                    #if canImport(GoogleSignIn)
                    _ = GIDSignIn.sharedInstance.handle(url)
                    #endif
                }
        }
    }
}

private final class CareViaNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
}
