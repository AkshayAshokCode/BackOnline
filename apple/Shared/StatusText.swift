import SwiftUI

/// Status headline, caption and colour, shared by the iPhone screen and the Mac menu.
extension AlertController {
    var title: String {
        if isRinging {
            return isTestRing ? String(localized: "🔔 Test alarm") : String(localized: "✓ The internet is back!")
        }
        switch connection.status {
        case .checking: return String(localized: "Checking your connection…")
        case .online: return recentlyBack ? String(localized: "You are back online") : String(localized: "You are online")
        case .signInNeeded: return String(localized: "Sign-in needed")
        case .noInternet: return String(localized: "Connected, but no internet")
        case .disconnected:
            return connection.mobileWorks ? String(localized: "Wi-Fi disconnected") : String(localized: "Not connected")
        }
    }

    /// "Waiting since 10:42", "Back after 42 minutes", or the connection in use
    var caption: String? {
        if isTestRing { return nil }
        if let since = armedSince { return String(localized: "Waiting since \(Copy.time(since))") }
        if let lastBack, isRinging || recentlyBack { return Copy.backAfter(lastBack.waited) }
        if connection.mobileWorks { return String(localized: "Mobile data works") }
        if connection.status == .disconnected || connection.status == .checking { return nil }
        return connection.medium?.name
    }

    /// Green online, amber connected-but-waiting, muted red otherwise
    var statusColor: Color {
        if isRinging { return Brand.green }
        switch connection.status {
        case .checking: return Brand.muted
        case .online: return Brand.green
        case .noInternet, .signInNeeded: return Brand.amber
        case .disconnected: return connection.mobileWorks ? Brand.amber : Brand.red
        }
    }

    /// The friendly "take a break" line for this moment; changes every 8 seconds
    func waitingLine(at date: Date) -> String {
        let long = armedSince.map { date.timeIntervalSince($0) >= Self.longOutage } ?? false
        let lines = long ? Copy.longOutageLines : Copy.waitingLines
        return lines[Int(date.timeIntervalSince1970 / 8) % lines.count]
    }
}
