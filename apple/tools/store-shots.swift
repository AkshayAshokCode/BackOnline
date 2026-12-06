// Composes the App Store screenshots from raw captures. Run from apple/: swift tools/store-shots.swift
//
// Raw captures (see store/README.md for how to make them) go in build/shots-raw/:
//   iphone-offline.png, iphone-armed.png, iphone-ringing.png   1320 × 2868 (6.9" simulator)
//   menu-noInternet.png, menu-armed.png, ring.png              Mac windows (Retina, light appearance)
// Output in store/screenshots/: iPhone 1320 × 2868, Mac 2880 × 1800. Both are accepted App Store sizes.
import AppKit

let raw = "build/shots-raw"
let out = "store/screenshots"

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func load(_ name: String) -> CGImage {
    let image = NSImage(contentsOfFile: "\(raw)/\(name)")!
    return image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
}

/// Draws on a canvas with y growing downwards, writes an opaque PNG (App Store rejects alpha).
func canvas(_ w: Int, _ h: Int, _ name: String, draw: (CGContext) -> Void) {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    draw(ctx)
    try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
    try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
    print("\(out)/\(name).png")
}

func gradient(_ ctx: CGContext, _ size: CGSize, _ top: CGColor, _ bottom: CGColor) {
    let g = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
}

/// Text in a box; returns the height used.
@discardableResult
func text(_ string: String, in rect: CGRect, size: CGFloat, weight: NSFont.Weight, color: CGColor,
          align: NSTextAlignment = .center) -> CGFloat {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineHeightMultiple = 1.05
    let attributed = NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: NSColor(cgColor: color)!,
        .paragraphStyle: style,
    ])
    let height = attributed.boundingRect(with: rect.size, options: [.usesLineFragmentOrigin]).height
    attributed.draw(with: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: height + 4),
                    options: [.usesLineFragmentOrigin])
    return height
}

/// An image with rounded corners and a soft shadow. The image is drawn upright on the flipped canvas.
func card(_ ctx: CGContext, _ image: CGImage, crop: CGRect? = nil, in rect: CGRect, radius: CGFloat) {
    let image = crop.flatMap { image.cropping(to: $0) } ?? image
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 24), blur: 80, color: color(0x000000, 0.28))
    ctx.addPath(path)
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
    ctx.restoreGState()
}

// MARK: - iPhone, 1320 × 2868

let iphone: [(file: String, headline: String, sub: String)] = [
    ("iphone-offline", "Internet down?\nTap once.", "Then stop checking. BackOnline watches for you."),
    ("iphone-armed", "Lock your phone.\nDo something else.", "BackOnline keeps checking in the background."),
    ("iphone-ringing", "It rings when the\ninternet is back", "Even on silent. And it tells you how long it was down."),
]
for (i, shot) in iphone.enumerated() {
    canvas(1320, 2868, "iphone-\(i + 1)") { ctx in
        gradient(ctx, CGSize(width: 1320, height: 2868), color(0x1E9E6A), color(0x13744D))
        var y: CGFloat = 170
        y += text(shot.headline, in: CGRect(x: 80, y: y, width: 1160, height: 400), size: 112, weight: .bold, color: color(0xFFFFFF))
        y += 36
        text(shot.sub, in: CGRect(x: 120, y: y, width: 1080, height: 200), size: 50, weight: .medium, color: color(0xFFFFFF, 0.85))
        // The phone screen, scaled down, running off the bottom edge
        let width: CGFloat = 1040
        card(ctx, load("\(shot.file).png"), in: CGRect(x: (1320 - width) / 2, y: 760, width: width, height: width * 2868 / 1320), radius: 110)
    }
}

// MARK: - Mac, 2880 × 1800

/// A simple menu bar with the BackOnline mark, so the menu reads as a menu-bar app.
func menuBar(_ ctx: CGContext, markColor: CGColor) -> CGPoint {
    ctx.setFillColor(color(0xFFFFFF, 0.55))
    ctx.fill(CGRect(x: 0, y: 0, width: 2880, height: 64))
    text("9:41", in: CGRect(x: 2640, y: 12, width: 200, height: 40), size: 30, weight: .medium, color: color(0x17201C), align: .right)
    // The mark, 36 px wide, left of the clock
    let origin = CGPoint(x: 2560, y: 14)
    let points: [(CGFloat, CGFloat)] = [(2, 13), (6.5, 13), (8.5, 9), (11, 17), (13.5, 10.5), (15.5, 14), (21.5, 6.5)]
    ctx.beginPath()
    for (i, (x, y)) in points.enumerated() {
        let p = CGPoint(x: origin.x + x * 1.5, y: origin.y + y * 1.5)
        if i == 0 { ctx.move(to: p) } else { ctx.addLine(to: p) }
    }
    ctx.setStrokeColor(markColor)
    ctx.setLineWidth(4)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    return CGPoint(x: origin.x + 18, y: 64)
}

func macBackground(_ ctx: CGContext) {
    gradient(ctx, CGSize(width: 2880, height: 1800), color(0x1E9E6A), color(0x0E5A3B))
}

func headline(_ ctx: CGContext, _ title: String, _ sub: String) {
    var y: CGFloat = 560
    y += text(title, in: CGRect(x: 200, y: y, width: 1300, height: 500), size: 120, weight: .bold, color: color(0xFFFFFF), align: .left)
    text(sub, in: CGRect(x: 200, y: y + 40, width: 1200, height: 300), size: 52, weight: .medium, color: color(0xFFFFFF, 0.85), align: .left)
}

/// The menu captures include an empty title-bar strip (56 px) at the top; cut it off.
func menuShot(_ name: String, title: String, sub: String, file: String, mark: UInt32) {
    canvas(2880, 1800, name) { ctx in
        macBackground(ctx)
        let anchor = menuBar(ctx, markColor: color(mark))
        let image = load(file)
        let crop = CGRect(x: 0, y: 56, width: image.width, height: image.height - 56)
        let scale: CGFloat = 2.0
        let size = CGSize(width: crop.width * scale, height: crop.height * scale)
        card(ctx, image, crop: crop, in: CGRect(x: min(anchor.x - size.width / 2, 2880 - size.width - 40), y: anchor.y + 20,
                                                 width: size.width, height: size.height), radius: 32)
        headline(ctx, title, sub)
    }
}

menuShot("mac-1", title: "Internet down?\nClick once.", sub: "BackOnline lives in your menu bar and watches the connection for you.",
         file: "menu-noInternet.png", mark: 0xE0A030)
canvas(2880, 1800, "mac-2") { ctx in
    macBackground(ctx)
    _ = menuBar(ctx, markColor: color(0x17201C))
    let image = load("ring.png")
    let scale: CGFloat = 1.6
    let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
    card(ctx, image, in: CGRect(x: 2880 - size.width - 260, y: (1800 - size.height) / 2 + 30, width: size.width, height: size.height), radius: 36)
    headline(ctx, "Your Mac rings\nwhen it is back", "It waits until the internet really works, then tells you how long it was down.")
}
menuShot("mac-3", title: "Do something else", sub: "Your Mac stays awake while BackOnline waits. No account, no tracking.",
         file: "menu-armed.png", mark: 0xE0A030)
