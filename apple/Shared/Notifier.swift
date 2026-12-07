import Foundation
import UserNotifications

/// Local notifications. There is no server: everything is posted by the app itself.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    /// Called when the user taps, swipes away or stops the ringing notification
    var onStop: (() -> Void)?

    private let center = UNUserNotificationCenter.current()

    private enum ID {
        static let ringing = "ringing"
        static let back = "back"
        static let closed = "closed"
        static let timedOut = "timedOut"
        static let ringCategory = "ring"
        static let stopAction = "stop"
    }

    override private init() {
        super.init()
        center.delegate = self
        let stop = UNNotificationAction(identifier: ID.stopAction, title: String(localized: "Stop"))
        center.setNotificationCategories([
            UNNotificationCategory(identifier: ID.ringCategory, actions: [stop], intentIdentifiers: [],
                                   options: [.customDismissAction])
        ])
    }

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Asks the first time. True when BackOnline may post its alerts.
    func ensurePermission() async -> Bool {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        case .denied:
            return false
        default:
            return true
        }
    }

    /// False only when the user turned notifications off for BackOnline.
    func isAllowed() async -> Bool {
        await center.notificationSettings().authorizationStatus != .denied
    }

    /// Ring style: the app plays the alarm, so the notification itself is silent
    func postRinging(title: String, body: String) {
        post(id: ID.ringing, title: title, body: body, sound: nil, category: ID.ringCategory)
    }

    /// Notification style, or a quiet record of a moment the user may have missed
    func postBack(waited: String, line: String) {
        post(id: ID.back, title: String(localized: "✓ The internet is back!"), body: "\(waited). \(line)", sound: .default)
    }

    func postTimedOut(hours: Int) {
        post(id: ID.timedOut, title: String(localized: "BackOnline stopped waiting"),
             body: String(localized: "The internet was still down after \(hours) hours. Turn the alert on again if you need it."),
             sound: nil)
    }

    /// iPhone App Store build: iOS stops BackOnline when it leaves the screen
    func postClosedWarning() {
        post(id: ID.closed, title: String(localized: "BackOnline is not watching"),
             body: String(localized: "BackOnline was closed, so it stopped waiting. Open it again to keep waiting."),
             sound: .default)
    }

    func removeRinging() {
        center.removeDeliveredNotifications(withIdentifiers: [ID.ringing])
    }

    func removeClosedWarning() {
        center.removeDeliveredNotifications(withIdentifiers: [ID.closed])
    }

    private func post(id: String, title: String, body: String, sound: UNNotificationSound?, category: String? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = sound
        if let category { content.categoryIdentifier = category }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Show notifications even while BackOnline is open
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        // Tap, Stop or swipe: the user has seen it
        Task { @MainActor in self.onStop?() }
        completionHandler()
    }
}
