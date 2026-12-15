import Foundation
import CaesuraCore

enum BreakAppearanceTests {
    static func registerAll() {
        TestRunner.register("break appearance: black/white follows the theme", themeColor)
        TestRunner.register("break appearance: a translucent black/white stays readable", readableOpacity)
        TestRunner.register("break appearance: a custom colour is left as it is", customColor)
        TestRunner.register("break appearance: the contrast of the ink", contrast)
    }

    /// White with black ink in the light theme, black with white ink in the
    /// dark one — whatever the custom colour says.
    static func themeColor() throws {
        let light = BreakAppearance.palette(color: "#478484", followsTheme: true, theme: .light,
                                            transparent: false, opacity: 0.9)
        try expectEqual(light.color, "#FFFFFF")
        try expectEqual(light.ink, "#000000")
        try expectEqual(light.opacity, 1, "a solid break is opaque")
        try expectEqual(light.background, "#FFFFFFFF")

        let dark = BreakAppearance.palette(color: "#478484", followsTheme: true, theme: .dark,
                                           transparent: false, opacity: 0.9)
        try expectEqual(dark.color, "#000000")
        try expectEqual(dark.ink, "#FFFFFF")
        try expectEqual(dark.background, "#000000FF")
    }

    /// A translucent black/white is drawn at least as opaque as the ink needs
    /// to stay readable over a black and over a white backdrop; the preference
    /// itself is only read, never rewritten here.
    static func readableOpacity() throws {
        for theme in [BreakAppearance.Theme.light, .dark] {
            let requested = 0.1
            let palette = BreakAppearance.palette(color: "#478484", followsTheme: true, theme: theme,
                                                  transparent: true, opacity: requested)
            try expectTrue(palette.opacity > requested, "a low opacity is raised for the text")
            try expectTrue(palette.opacity < 0.6, "the break stays translucent")
            for backdrop in ["#000000", "#FFFFFF"] {
                let contrast = BreakAppearance.contrast(ink: palette.ink, color: palette.color,
                                                        opacity: palette.opacity, over: backdrop)
                try expectTrue(contrast >= BreakAppearance.minimumContrast,
                               "the ink keeps \(contrast) over \(backdrop) in the \(theme) theme")
            }
            // One step less is not enough: the floor is the smallest opacity that does.
            let below = palette.opacity - 0.005
            let worst = min(BreakAppearance.contrast(ink: palette.ink, color: palette.color,
                                                     opacity: below, over: "#000000"),
                            BreakAppearance.contrast(ink: palette.ink, color: palette.color,
                                                     opacity: below, over: "#FFFFFF"))
            try expectTrue(worst < BreakAppearance.minimumContrast, "the floor is not lower than it has to be")
        }

        // The number the preferences show keeps the text readable in both themes.
        let percent = BreakAppearance.themeReadablePercent
        try expectTrue(percent >= 46 && percent <= 60, "the floor is about half opaque (got \(percent)%)")
        for theme in [BreakAppearance.Theme.light, .dark] {
            let palette = BreakAppearance.palette(color: "", followsTheme: true, theme: theme,
                                                  transparent: true, opacity: Double(percent) / 100)
            try expectTrue(palette.opacity <= Double(percent) / 100 + 0.0001,
                           "\(percent)% needs no raise in the \(theme) theme")
        }

        // Less transparency: opaque, whatever the opacity says.
        let opaque = BreakAppearance.palette(color: "#478484", followsTheme: true, theme: .dark,
                                             transparent: true, opacity: 0.2, opaque: true)
        try expectEqual(opaque.opacity, 1)
        try expectEqual(opaque.background, "#000000FF")
    }

    /// A custom colour keeps its ink and the opacity the reader chose.
    static func customColor() throws {
        let frosted = BreakAppearance.palette(color: "#478484", followsTheme: false, theme: .light,
                                              transparent: true, opacity: 0.382)
        try expectEqual(frosted.color, "#478484")
        try expectEqual(frosted.ink, "#FFFFFF", "the ink of a custom colour is unchanged")
        try expectEqual(frosted.opacity, 0.382)
        try expectEqual(frosted.background, Utils.backgroundColor(color: "#478484", transparentMode: true,
                                                                  opacity: 0.382))

        let snow = BreakAppearance.palette(color: "#ffffff", followsTheme: false, theme: .dark,
                                           transparent: false, opacity: 0.9)
        try expectEqual(snow.ink, "#000000")
        try expectEqual(snow.background, "#ffffffFF")

        // An unsafe opacity falls back to the default of the storage, as before.
        let unsafe = BreakAppearance.palette(color: "#478484", followsTheme: false, theme: .light,
                                             transparent: true, opacity: .nan)
        try expectEqual(unsafe.opacity, 0.9)
    }

    /// The contrast of the ink: black on white and white on black are the
    /// extremes, a colour on itself has none.
    static func contrast() throws {
        try expectTrue(abs(BreakAppearance.contrast(ink: "#000000", color: "#FFFFFF", opacity: 1,
                                                    over: "#000000") - 21) < 0.01)
        try expectTrue(abs(BreakAppearance.contrast(ink: "#FFFFFF", color: "#000000", opacity: 1,
                                                    over: "#FFFFFF") - 21) < 0.01)
        try expectTrue(abs(BreakAppearance.contrast(ink: "#478484", color: "#478484", opacity: 1,
                                                    over: "#000000") - 1) < 0.0001)
        // A translucent white over black is grey: the black ink still reads.
        let grey = BreakAppearance.contrast(ink: "#000000", color: "#FFFFFF", opacity: 0.5, over: "#000000")
        try expectTrue(grey > 4.5 && grey < 21, "got \(grey)")
        // An unreadable colour cannot be parsed: no contrast is claimed.
        try expectEqual(BreakAppearance.contrast(ink: "not-a-colour", color: "#FFFFFF", opacity: 1,
                                                 over: "#000000"), 1)
    }
}
