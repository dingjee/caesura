import AppKit
import SwiftUI

extension Color {
    /// Parses legacy "#RRGGBB" (and #RRGGBBAA) color strings.
    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6 || value.count == 8 else { return nil }
        var rgba: UInt64 = 0
        Scanner(string: value).scanHexInt64(&rgba)
        switch value.count {
        case 6:
            self.init(red: Double((rgba >> 16) & 0xFF) / 255,
                      green: Double((rgba >> 8) & 0xFF) / 255,
                      blue: Double(rgba & 0xFF) / 255)
        default:
            self.init(red: Double((rgba >> 24) & 0xFF) / 255,
                      green: Double((rgba >> 16) & 0xFF) / 255,
                      blue: Double((rgba >> 8) & 0xFF) / 255,
                      opacity: Double(rgba & 0xFF) / 255)
        }
    }

    /// The "#RRGGBB" value of a colour, in the sRGB colour space: the form
    /// every theme is stored in. Nil when the colour cannot be resolved (a
    /// dynamic colour without a concrete appearance).
    var hexString: String? {
        guard let rgb = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        let components = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
            .map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", components[0], components[1], components[2])
    }
}
