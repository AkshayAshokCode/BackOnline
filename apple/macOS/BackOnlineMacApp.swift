import SwiftUI

/// A menu-bar app: no Dock icon and no window, just the BackOnline mark next to the clock.
@main
struct BackOnlineMacApp: App {
    @State private var alert = AlertController()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(alert: alert)
        } label: {
            MenuLabel(alert: alert)
        }
        .menuBarExtraStyle(.window)
    }
}

/// The menu-bar icon: plain when online, coloured when something needs attention.
private struct MenuLabel: View {
    let alert: AlertController

    var body: some View {
        Image(nsImage: Self.mark(color: color))
            .accessibilityLabel(Text(verbatim: "BackOnline: \(alert.title)"))
    }

    private var color: NSColor? {
        if alert.isRinging || alert.isArmed || !alert.isOnline && alert.connection.status != .checking {
            return NSColor(alert.isArmed && !alert.isRinging ? Brand.amber : alert.statusColor)
        }
        return nil
    }

    /// The mark as an 18 pt menu-bar image. With no colour it is a template, so macOS tints it.
    private static func mark(color: NSColor?) -> NSImage {
        let points: [CGPoint] = [
            CGPoint(x: 2, y: 13), CGPoint(x: 6.5, y: 13), CGPoint(x: 8.5, y: 9), CGPoint(x: 11, y: 17),
            CGPoint(x: 13.5, y: 10.5), CGPoint(x: 15.5, y: 14), CGPoint(x: 21.5, y: 6.5),
        ]
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let scale = 18.0 / 24
            let path = NSBezierPath()
            for (i, p) in points.enumerated() {
                let point = NSPoint(x: p.x * scale, y: p.y * scale)
                if i == 0 { path.move(to: point) } else { path.line(to: point) }
            }
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            (color ?? .black).setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = color == nil
        return image
    }
}
