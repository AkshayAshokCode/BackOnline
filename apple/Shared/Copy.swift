import Foundation

/**
 * Text built in code. Same wording as the Android app: users in every country read it, many in
 * English as a second language, so keep it short and literal, with no idioms or puns.
 */
enum Copy {
    /// "Back after 42 minutes": counted from when the user armed the alert.
    static func backAfter(_ waited: TimeInterval) -> String {
        String(localized: "Back after \(duration(waited))")
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if totalMinutes < 1 { return String(localized: "less than a minute") }
        if hours == 0 { return minutesText(minutes) }
        if minutes == 0 { return hoursText(hours) }
        return "\(hoursText(hours)) \(minutesText(minutes))"
    }

    private static func minutesText(_ n: Int) -> String {
        n == 1 ? String(localized: "1 minute") : String(localized: "\(n) minutes")
    }

    private static func hoursText(_ n: Int) -> String {
        n == 1 ? String(localized: "1 hour") : String(localized: "\(n) hours")
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    /// Shown one at a time while waiting
    static let waitingLines = [
        String(localized: "The internet is taking a break. You can take one too."),
        String(localized: "Good time to talk to someone near you. 🙂"),
        String(localized: "Rest your eyes. Look at something far away."),
        String(localized: "Open a window. Get some fresh air. 🌿"),
        String(localized: "Drink some water. Stretch a little."),
        String(localized: "Step outside for a few minutes, if you can."),
        String(localized: "Make a warm drink. We will wait for you. ☕"),
        String(localized: "Call a friend or a family member."),
        String(localized: "Read a few pages of a book. 📖"),
        String(localized: "No need to check your phone. We are checking for you."),
    ]

    /// Used after waiting for more than 1 hour
    static let longOutageLines = [
        String(localized: "The internet is still down. We are still watching."),
        String(localized: "Still waiting. Maybe go for a short walk? 🚶"),
        String(localized: "This is taking a while. Do something you enjoy. We will tell you."),
    ]

    static let backLines = [
        String(localized: "You are online again."),
        String(localized: "Welcome back! We hope you had a nice break. 🌿"),
        String(localized: "You are online again, and you did not have to check once."),
    ]
}
