import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Colour construction helpers used to build the app's design-system palettes.
extension Color {
    /// Creates a colour from a hex string such as `"#RRGGBB"` or `"#RRGGBBAA"` (the leading `#` is
    /// optional). Falls back to opaque black if the string can't be parsed.
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#").union(.whitespaces))
        var value: UInt64 = 0
        let parsed = Scanner(string: sanitized).scanHexInt64(&value)

        let red, green, blue, alpha: Double
        switch (parsed, sanitized.count) {
        case (true, 6): // RRGGBB
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
            alpha = 1
        case (true, 8): // RRGGBBAA
            red = Double((value & 0xFF00_0000) >> 24) / 255
            green = Double((value & 0x00FF_0000) >> 16) / 255
            blue = Double((value & 0x0000_FF00) >> 8) / 255
            alpha = Double(value & 0x0000_00FF) / 255
        default: // unparseable, or an unsupported digit count → opaque black
            red = 0
            green = 0
            blue = 0
            alpha = 1
        }
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    #if canImport(UIKit)
    /// A colour that resolves to `light` in light appearance and `dark` in dark appearance, so every
    /// semantic token in a ``Palette`` adapts automatically.
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
    #endif
}
