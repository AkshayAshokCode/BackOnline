import SwiftUI

/**
 * BackOnline palette, same as Android: calm and reassuring. Green means online, warm amber means
 * waiting, a muted red means disconnected — never an alarming red as the main colour.
 */
enum Brand {
    static let green = Color(hex: 0x1E9E6A)
    static let amber = Color(hex: 0xE0A030)
    static let red   = Color(hex: 0xD2584C)

    static let primary    = Color(light: 0x1E9E6A, dark: 0x3CC78D)
    static let background = Color(light: 0xF6F7F5, dark: 0x0F1513)
    static let text       = Color(light: 0x17201C, dark: 0xE6ECE9)
    static let muted      = Color(light: 0x5E6A64, dark: 0x9AA7A1)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// A colour that follows light and dark mode.
    init(light: UInt32, dark: UInt32) {
        #if os(iOS)
        self.init(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
        #else
        self.init(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(Color(hex: dark)) : NSColor(Color(hex: light))
        })
        #endif
    }
}
