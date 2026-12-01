import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import FirebaseMessaging
import UIKit
import UserNotifications

/// Push for partner interactions (spec §6: Cloud Functions → FCM → APNs → iPhone).
/// Registers the FCM token under users/{uid}/devices/{deviceId} (owner-only by Rules) and removes it
/// on sign-out. Only runs when Firebase is configured.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        guard FirebaseApp.app() != nil else { return true }
        Messaging.messaging().delegate = self
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        guard FirebaseApp.app() != nil else { return }
        Messaging.messaging().apnsToken = deviceToken
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        Task { await PushRegistrar.store(token: fcmToken) }
    }

    /// Show banners while the app is open too.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    /// Tapping an interaction push opens the inbox (deep link handled by the app's router).
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        if (info["kind"] as? String) == "interaction" {
            await MainActor.run {
                NotificationCenter.default.post(name: .ourDaysOpenInbox, object: nil, userInfo: ["type": info["type"] as? String ?? ""])
            }
        }
    }
}

extension Notification.Name {
    static let ourDaysOpenInbox = Notification.Name("ourDays.openInbox")
}

enum PushRegistrar {
    /// Stable per install; regenerated after reinstall (token rotation handled by re-registering).
    static var deviceID: String {
        let key = "pushDeviceIdentifier"
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }

    static func store(token: String) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let interactions = UserDefaults.standard.object(forKey: NotificationPreferenceKeys.interactions) as? Bool ?? true
        try? await Firestore.firestore().collection("users").document(uid).collection("devices").document(deviceID).setData([
            "fcmToken": token,
            "platform": "ios",
            "pushPreferences": ["interactions": interactions],
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }

    /// Re-registers after sign-in or when the interaction toggle changes.
    static func refresh() async {
        guard FirebaseApp.app() != nil, let token = try? await Messaging.messaging().token() else { return }
        await store(token: token)
    }

    /// Called before sign-out / account deletion so the old device stops receiving pushes (spec §11.3).
    static func unregister() async {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        try? await Firestore.firestore().collection("users").document(uid).collection("devices").document(deviceID).delete()
        try? await Messaging.messaging().deleteToken()
    }
}
