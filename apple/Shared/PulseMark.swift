import SwiftUI

/**
 * The BackOnline mark (same points as the app icon) in a soft disc, coloured by status.
 * - waiting: calm ripples spread outward — "we are watching".
 * - otherwise: a slow breathing glow.
 */
struct PulseMark: View {
    var color: Color
    var waiting: Bool

    private static let points: [CGPoint] = [
        CGPoint(x: 2, y: 13), CGPoint(x: 6.5, y: 13), CGPoint(x: 8.5, y: 9), CGPoint(x: 11, y: 17),
        CGPoint(x: 13.5, y: 10.5), CGPoint(x: 15.5, y: 14), CGPoint(x: 21.5, y: 6.5),
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let radius = min(size.width, size.height) / 2
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let disc = radius * 0.62

                if waiting {
                    for k in 0..<2 {
                        let p = (t / 2.4 + Double(k) / 2).truncatingRemainder(dividingBy: 1)
                        let r = disc + (radius - disc) * p
                        ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                   with: .color(color.opacity((1 - p) * 0.35)), lineWidth: radius * 0.025)
                    }
                }

                let breathe = 0.14 + 0.04 * sin(t * 2 * .pi / 4.4)
                ctx.fill(Path(ellipseIn: CGRect(x: center.x - disc, y: center.y - disc, width: 2 * disc, height: 2 * disc)),
                         with: .color(color.opacity(waiting ? 0.14 : breathe)))

                // Mark, scaled to sit inside the disc
                let unit = disc * 1.25 / 24
                let origin = CGPoint(x: center.x - 12 * unit, y: center.y - 12 * unit)
                var path = Path()
                for (i, p) in Self.points.enumerated() {
                    let point = CGPoint(x: origin.x + p.x * unit, y: origin.y + p.y * unit)
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                ctx.stroke(path, with: .color(color),
                           style: StrokeStyle(lineWidth: 2.2 * unit, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
