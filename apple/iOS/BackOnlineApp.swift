import SwiftUI

@main
struct BackOnlineApp: App {
    @State private var alert = AlertController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            PhoneHome(alert: alert)
                .tint(Brand.primary)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            // Opening the app stops the ring, as on Android: the user has seen it
            case .active: alert.resumed(stopRing: true)
            case .background: alert.appClosed()
            default: break
            }
        }
    }
}
