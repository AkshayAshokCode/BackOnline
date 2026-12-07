import AppKit
import IOKit.pwr_mgt
import SwiftUI

/**
 * Mac side of waiting and ringing. macOS lets BackOnline run in the background, so the only limit is
 * sleep: while waiting it keeps the Mac awake (the display can still turn off). A closed lid still
 * puts the Mac to sleep.
 */
@MainActor
enum Platform {
    /// Called on wake: a sleeping Mac could not watch
    static let watchedWhileAway = false

    static let missedText = String(localized: "Your Mac was asleep, so BackOnline could not alert you. The internet is back now.")

    private static var sleepAssertion: IOPMAssertionID = 0
    private static var wakeObserver: NSObjectProtocol?

    static func openNotificationSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") {
            NSWorkspace.shared.open(url)
        }
    }

    static func attach(_ controller: AlertController) {
        // Asleep, the Mac could not watch: check again on wake
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak controller] _ in
            MainActor.assumeIsolated { controller?.resumed(stopRing: false) }
        }
        #if DEBUG
        StoreSnapshots.start(controller)
        #endif
    }

    static func waitingStarted() {
        guard sleepAssertion == 0 else { return }
        IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                    "Waiting for the internet to come back" as CFString,
                                    &sleepAssertion)
    }

    static func waitingEnded() {
        guard sleepAssertion != 0 else { return }
        IOPMAssertionRelease(sleepAssertion)
        sleepAssertion = 0
    }

    static func ringStarted(_ controller: AlertController) {
        RingWindow.shared.show(controller)
    }

    static func ringEnded() {
        RingWindow.shared.close()
    }
}

/// A small window in the middle of the screen, on every Space, with one big Stop button.
@MainActor
final class RingWindow: NSObject, NSWindowDelegate {
    static let shared = RingWindow()

    private var window: NSWindow?
    private weak var controller: AlertController?

    func show(_ controller: AlertController) {
        self.controller = controller
        let host = NSHostingController(rootView: RingView(alert: controller))
        host.sizingOptions = .preferredContentSize
        let window = NSPanel(contentRect: NSRect(origin: .zero, size: host.view.fittingSize),
                             styleMask: [.titled, .closable, .fullSizeContentView],
                             backing: .buffered, defer: false)
        window.contentViewController = host
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        // macOS may not bring BackOnline to the front (another app is in use), so the panel must
        // stay visible while BackOnline is in the background
        window.hidesOnDeactivate = false
        window.delegate = self
        window.center()
        window.orderFrontRegardless()
        NSApp.activate()
        self.window = window
    }

    func close() {
        let window = self.window
        self.window = nil
        window?.close()
    }

    // Closing the window stops the sound
    func windowWillClose(_ notification: Notification) {
        window = nil
        controller?.stopRinging()
    }
}

private struct RingView: View {
    let alert: AlertController

    var body: some View {
        VStack(spacing: 12) {
            PulseMark(color: Brand.green, waiting: false)
                .frame(width: 120, height: 120)
            Text("✓ The internet is back!")
                .font(.title.weight(.semibold))
                .foregroundStyle(Brand.text)
            if let back = alert.lastBack {
                Text(Copy.backAfter(back.waited))
                    .font(.title3)
                    .foregroundStyle(Brand.muted)
            }
            Text(alert.backLine)
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
            Button {
                alert.stopRinging()
            } label: {
                Text("Stop the sound").font(.headline).frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .padding(.top, 8)
        }
        .padding(32)
        .frame(width: 380)
        .tint(Brand.primary)
    }
}
