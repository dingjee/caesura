import Foundation

/// What a break window is painted with, and what is written on it.
public struct BreakPalette: Equatable {
    /// The base colour, "#RRGGBB".
    public let color: String
    /// The background as it is drawn: the base colour with its alpha.
    public let background: String
    /// The ink of the text: "#000000" or "#FFFFFF".
    public let ink: String
    /// The opacity the background is really drawn at (1 = opaque).
    public let opacity: Double
}

/// The appearance of a break window: one theme, one background, one readable ink.
///
/// The rules, in the order they are applied:
///
/// 1. **One appearance.** The window is drawn with the appearance of the app
///    (the Theme setting: the system theme, unless Light or Dark is forced).
///    The backdrop material and the glass controls follow it, and so does the
///    black/white colour: white in the light theme, black in the dark one. A
///    custom colour is an explicit choice and never changes with the theme.
/// 2. **The background mode composes.** Solid is the base colour, opaque.
///    Translucent and Frosted draw it at the opacity over the desktop (Frosted
///    over its blurred material).
/// 3. **The text stays readable.** The ink is the one the base colour reads
///    with. A translucent black or white lets the desktop through, so the
///    background drifts towards the colour of whatever is behind it: it is
///    drawn at least as opaque as the ink needs to keep the minimum contrast
///    over a black and over a white backdrop. The stored opacity is never
///    rewritten, and a custom colour keeps the opacity the reader chose.
public enum BreakAppearance {
    /// The key of the preference: the colour of the breaks follows the theme
    /// (black/white) instead of the custom colour.
    public static let followsThemeKey = "breakColorFollowsTheme"

    /// The appearance a window is drawn with.
    public enum Theme {
        case light
        case dark
    }

    /// The contrast the text of a break keeps at least (WCAG 2.x AA for body
    /// text), whatever is behind a translucent background.
    public static let minimumContrast: Double = 4.5

    /// The colour of a break that follows the theme: white in the light
    /// theme, black in the dark one.
    public static func themeColor(theme: Theme) -> String {
        theme == .dark ? "#000000" : "#FFFFFF"
    }

    /// The palette of a break.
    ///
    /// - Parameters:
    ///   - color: the custom colour, used when `followsTheme` is false.
    ///   - followsTheme: true for the black/white of the theme.
    ///   - theme: the appearance the window is drawn with.
    ///   - transparent: the background mode is Translucent or Frosted.
    ///   - opacity: the opacity of the Translucent/Frosted mode (0...1).
    ///   - opaque: the system asks for less transparency.
    public static func palette(color: String, followsTheme: Bool, theme: Theme,
                               transparent: Bool, opacity: Double,
                               opaque: Bool = false) -> BreakPalette {
        let base = followsTheme ? themeColor(theme: theme) : color
        // The readable foreground follows the luminance of the break
        // background, not the appearance of the application (legacy: white
        // text, black on Snow white).
        let ink = Utils.foregroundColor(forBackground: base)
        var alpha = 1.0
        if transparent && !opaque {
            alpha = min(max(opacity.isFinite ? opacity : 0.9, 0), 1)
            if followsTheme {
                alpha = readableOpacity(color: base, ink: ink, requested: alpha)
            }
        }
        return BreakPalette(color: base,
                            background: Utils.backgroundColor(color: base, transparentMode: alpha < 1,
                                                             opacity: alpha),
                            ink: ink,
                            opacity: alpha)
    }

    /// The smallest opacity — from `requested` upwards — at which `ink` keeps
    /// the minimum contrast over a black and over a white backdrop. The
    /// background cannot get more opaque than 1.
    public static func readableOpacity(color: String, ink: String, requested: Double) -> Double {
        var alpha = min(max(requested.isFinite ? requested : 0, 0), 1)
        while alpha < 1 {
            if min(contrast(ink: ink, color: color, opacity: alpha, over: "#000000"),
                   contrast(ink: ink, color: color, opacity: alpha, over: "#FFFFFF")) >= minimumContrast {
                return alpha
            }
            alpha = min(alpha + 0.005, 1)
        }
        return 1
    }

    /// The opacity a translucent black/white break is never drawn below, in
    /// percent: the stricter of the two themes.
    public static var themeReadablePercent: Int {
        let light = readableOpacity(color: themeColor(theme: .light), ink: "#000000", requested: 0)
        let dark = readableOpacity(color: themeColor(theme: .dark), ink: "#FFFFFF", requested: 0)
        return Int((max(light, dark) * 100).rounded(.up))
    }

    /// The contrast of `ink` over `color` drawn at `opacity` over `backdrop`
    /// (WCAG 2.x: the ratio of the relative luminances).
    public static func contrast(ink: String, color: String, opacity: Double, over backdrop: String) -> Double {
        guard let inkRGB = Utils.rgbComponents(of: ink),
              let background = composite(color: color, opacity: opacity, over: backdrop) else { return 1 }
        let a = luminance(inkRGB)
        let b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// `color` at `opacity` over `backdrop`, channel by channel, the way the
    /// window composites it.
    private static func composite(color: String, opacity: Double,
                                  over backdrop: String) -> (red: Double, green: Double, blue: Double)? {
        guard let a = Utils.rgbComponents(of: color), let b = Utils.rgbComponents(of: backdrop) else {
            return nil
        }
        let alpha = min(max(opacity.isFinite ? opacity : 1, 0), 1)
        return (red: alpha * a.red + (1 - alpha) * b.red,
                green: alpha * a.green + (1 - alpha) * b.green,
                blue: alpha * a.blue + (1 - alpha) * b.blue)
    }

    /// The relative luminance of an sRGB colour (WCAG 2.x).
    private static func luminance(_ rgb: (red: Double, green: Double, blue: Double)) -> Double {
        func linear(_ channel: Double) -> Double {
            let value = min(max(channel / 255, 0), 1)
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
    }
}
