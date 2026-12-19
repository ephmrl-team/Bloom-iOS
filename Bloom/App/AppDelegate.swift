import BloomCore
import Foundation
import OSLog
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        registerIfAuthorized()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        PushNotificationCoordinator.shared.updateDeviceToken(token)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        Logger.bloom.error("remote notification registration failed: \(error, privacy: .public)")
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        await MainActor.run {
            let options: UNNotificationPresentationOptions =
                UIApplication.shared.applicationState == .active ? [] : [.banner, .sound, .badge]
            return options
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let chatID = response.actionIdentifier == UNNotificationDefaultActionIdentifier
            ? Self.chatID(from: userInfo)
            : nil

        // UIKit updates its state-restoration archive right after the notification callback.
        // Starting navigation inside the callback asserts there, so defer it to the main queue.
        if let chatID {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    PushNotificationCoordinator.shared.setPendingChatID(chatID)
                }
            }
        }
        completionHandler()
    }

    private func registerIfAuthorized() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            case .denied, .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }

    private nonisolated static func chatID(from userInfo: [AnyHashable: Any]) -> Int? {
        if let chatID = userInfo["chat_id"] as? Int {
            return chatID
        }
        if let chatID = userInfo["chat_id"] as? NSNumber {
            return chatID.intValue
        }
        if let chatID = userInfo["chat_id"] as? String {
            return Int(chatID)
        }
        return nil
    }
}
