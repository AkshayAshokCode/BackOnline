// Generates the Apple app icons and sounds. Run from apple/: swift tools/make-assets.swift
import AppKit

let green = NSColor(srgbRed: 0x1E / 255.0, green: 0x9E / 255.0, blue: 0x6A / 255.0, alpha: 1)

/// The BackOnline mark on a 24-unit grid: a pulse that ends in a check (same as Android).
let markPoints: [(CGFloat, CGFloat)] = [(2, 13), (6.5, 13), (8.5, 9), (11, 17), (13.5, 10.5), (15.5, 14), (21.5, 6.5)]

func png(size: Int, opaque: Bool, draw: (CGContext, CGFloat) -> Void) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let info = opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)!
    // Flip so y grows downwards, like the 24-unit grid
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: 1, y: -1)
    draw(ctx, CGFloat(size))
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

func strokeMark(_ ctx: CGContext, in rect: CGRect) {
    // Same proportions as the Android adaptive icon: the mark spans 57.6 of 108 units
    let unit = rect.width * 2.4 / 108
    let origin = CGPoint(x: rect.minX + rect.width * 25.2 / 108, y: rect.minY + rect.height * 25.2 / 108)
    ctx.beginPath()
    for (i, (x, y)) in markPoints.enumerated() {
        let p = CGPoint(x: origin.x + x * unit, y: origin.y + y * unit)
        if i == 0 { ctx.move(to: p) } else { ctx.addLine(to: p) }
    }
    ctx.setStrokeColor(NSColor.white.cgColor)
    ctx.setLineWidth(2.2 * unit)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
}

func write(_ data: Data, _ path: String) {
    let url = URL(fileURLWithPath: path)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! data.write(to: url)
}

// iPhone: full-bleed and opaque; iOS applies the rounded mask itself
write(png(size: 1024, opaque: true) { ctx, s in
    ctx.setFillColor(green.cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
    strokeMark(ctx, in: CGRect(x: 0, y: 0, width: s, height: s))
}, "iOS/Assets.xcassets/AppIcon.appiconset/icon-1024.png")

// Mac: a rounded square inside the standard macOS icon grid (824 of 1024), with a soft shadow
var macImages: [String] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let name = "mac-\(points)@\(scale)x.png"
        write(png(size: size, opaque: false) { ctx, s in
            let k = s / 1024
            let rect = CGRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k)
            let shape = CGPath(roundedRect: rect, cornerWidth: 185 * k, cornerHeight: 185 * k, transform: nil)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 10 * k), blur: 24 * k, color: NSColor.black.withAlphaComponent(0.3).cgColor)
            ctx.addPath(shape)
            ctx.setFillColor(green.cgColor)
            ctx.fillPath()
            ctx.restoreGState()
            // Larger than on iPhone: no system mask crops the Mac icon, so the mark can use more room
            strokeMark(ctx, in: rect.insetBy(dx: -rect.width * 0.12, dy: -rect.height * 0.12))
        }, "macOS/Assets.xcassets/AppIcon.appiconset/\(name)")
        macImages.append(#"{"filename":"\#(name)","idiom":"mac","scale":"\#(scale)x","size":"\#(points)x\#(points)"}"#)
    }
}

write(Data(#"{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}"#.utf8),
      "iOS/Assets.xcassets/AppIcon.appiconset/Contents.json")
write(Data(#"{"images":[\#(macImages.joined(separator: ","))],"info":{"author":"xcode","version":1}}"#.utf8),
      "macOS/Assets.xcassets/AppIcon.appiconset/Contents.json")
for catalog in ["iOS", "macOS"] {
    write(Data(#"{"info":{"author":"xcode","version":1}}"#.utf8), "\(catalog)/Assets.xcassets/Contents.json")
}

// Sounds: 16-bit mono WAV
func wav(seconds: Double, sample: (Double) -> Double) -> Data {
    let rate = 44_100
    let count = Int(seconds * Double(rate))
    var pcm = Data()
    for i in 0..<count {
        let v = Int16(max(-1, min(1, sample(Double(i) / Double(rate)))) * 32_000)
        withUnsafeBytes(of: v.littleEndian) { pcm.append(contentsOf: $0) }
    }
    var d = Data()
    func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
    func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
    d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + pcm.count)); d.append(contentsOf: Array("WAVE".utf8))
    d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
    d.append(contentsOf: Array("data".utf8)); u32(UInt32(pcm.count)); d.append(pcm)
    return d
}

// Alarm: three bright beeps, then a pause; loops every 1.2 s
write(wav(seconds: 1.2) { t in
    for start in [0.0, 0.2, 0.4] where t >= start && t < start + 0.13 {
        let local = t - start
        let envelope = min(1, local / 0.005) * min(1, (0.13 - local) / 0.03)
        let tone = sin(2 * .pi * 1046.5 * t) + 0.5 * sin(2 * .pi * 1568 * t)
        return 0.6 * envelope * tone
    }
    return 0
}, "Resources/alarm.wav")

// Silence for the personal iPhone build, which keeps an audio session open while waiting
write(wav(seconds: 1) { _ in 0 }, "Resources/silence.wav")

print("Assets written")
