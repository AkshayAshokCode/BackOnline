#if DEBUG
import AppKit
import SwiftUI

/**
 * App Store screenshots without screen recording permission (an app may always capture its own
 * windows): launch with `-storeSnapshots YES` (plus `-fakeOutageSeconds` / `-autoArm`). Every 2 seconds
 * the menu content (shown in a window in the screen corner) and the ring window are saved as PNGs in the
 * app container's Documents folder, one file per state. Light appearance, for consistent screenshots.
 */
@MainActor
enum StoreSnapshots {
    private static var window: NSWindow?

    static func start(_ alert: AlertController) {
        guard UserDefaults.standard.bool(forKey: "storeSnapshots") else { return }
        Task {
            while true {
                try? await Task.sleep(for: .seconds(2))
                // NSApp does not exist yet while the App struct is being created
                NSApp.appearance = NSAppearance(named: .aqua)
                if alert.isRinging {
                    // The ring window must be the key window, or its button draws grey
                    window?.orderOut(nil)
                    guard let panel = NSApp.windows.first(where: { $0 is NSPanel && $0.isVisible }) else { continue }
                    NSApp.activate(ignoringOtherApps: true)
                    panel.makeKeyAndOrderFront(nil)
                    try? await Task.sleep(for: .milliseconds(300))
                    capture(panel, name: "ring")
                    continue
                }
                let state = alert.isArmed ? "armed" : "\(alert.connection.status)"
                showMenu(alert)
                try? await Task.sleep(for: .milliseconds(300))
                if let window { capture(window, name: "menu-\(state)") }
            }
        }
    }

    private static func showMenu(_ alert: AlertController) {
        let host = NSHostingView(rootView: MenuContent(alert: alert))
        // Titled (hidden title bar) so it can be the key window: inactive windows draw the green button grey
        let window = self.window ?? NSWindow(contentRect: .zero, styleMask: [.titled, .fullSizeContentView],
                                             backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.contentView = host
        window.backgroundColor = .windowBackgroundColor
        window.setContentSize(host.fittingSize)
        window.setFrameTopLeftPoint(NSPoint(x: 40, y: (NSScreen.main?.visibleFrame.maxY ?? 800) - 40))
        window.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    @available(macOS, deprecated: 14)
    private static func capture(_ window: NSWindow, name: String) {
        guard let image = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(window.windowNumber),
                                                  [.boundsIgnoreFraming, .bestResolution]) else { return }
        let url = URL.documentsDirectory.appending(path: "\(name).png")
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
