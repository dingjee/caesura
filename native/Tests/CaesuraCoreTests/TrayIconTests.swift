import Foundation
import CaesuraCore

enum TrayIconTests {
    static func registerAll() {
        TestRunner.register("tray: default icon when style default", defaultIcon)
        TestRunner.register("tray: minutes number while running", minutesIcon)
        TestRunner.register("tray: progress while running", progressIcon)
        TestRunner.register("tray: no numeric suffix while paused or in break", noSuffix)
        TestRunner.register("tray: the icon changes as soon as breaks are paused", pausedIconChanges)
    }

    static func makeDescriptor(values: [String: SettingsValue], paused: Bool, reference: String? = "startMicrobreak", minutes: Int = 9, percentage: Int = 42) -> TrayIconDescriptor {
        TrayIconDescriptor(
            paused: paused,
            monochrome: values["useMonochromeTrayIcon"]?.boolValue ?? false,
            darkAppearance: false,
            trayIconStyle: values["trayIconStyle"]?.stringValue ?? "default",
            minutesRemaining: minutes,
            percentage: percentage,
            reference: reference
        )
    }

    static func defaultIcon() throws {
        let descriptor = makeDescriptor(values: ["trayIconStyle": .string("default")], paused: false)
        guard case .icon(let paused, let monochrome, let dark) = descriptor.appearance else {
            try fail("expected icon appearance")
        }
        try expectTrue(!paused && !monochrome && !dark)
    }

    static func minutesIcon() throws {
        let descriptor = makeDescriptor(values: ["trayIconStyle": .string("time")], paused: false, minutes: 9)
        guard case .minutes(let minutes, _, _, _) = descriptor.appearance else {
            try fail("expected minutes appearance")
        }
        try expectEqual(minutes, 9)
        // >= 100 minutes falls back to plain icon (legacy 0..99 bound)
        let tooMany = makeDescriptor(values: ["trayIconStyle": .string("time")], paused: false, minutes: 100)
        guard case .icon = tooMany.appearance else {
            try fail("expected fallback icon for 100 minutes")
        }
    }

    static func progressIcon() throws {
        let descriptor = makeDescriptor(values: ["trayIconStyle": .string("progress")], paused: false, percentage: 42)
        guard case .progress(let percent, _, _, _) = descriptor.appearance else {
            try fail("expected progress appearance")
        }
        try expectEqual(percent, 42)
    }

    static func noSuffix() throws {
        let paused = makeDescriptor(values: ["trayIconStyle": .string("time")], paused: true)
        guard case .icon = paused.appearance else {
            try fail("paused must not show minutes")
        }
        let running = makeDescriptor(values: ["trayIconStyle": .string("progress")], paused: false, reference: "finishBreak")
        guard case .icon = running.appearance else {
            try fail("finish reference must not show progress")
        }
        try expectFalse(running.showsNumericSuffix)
    }

    /// The icon of the menu bar follows the pause at once and in every style:
    /// the paused mark is never the running one, and it never carries the
    /// minutes or the progress of a schedule that is not running.
    static func pausedIconChanges() throws {
        for style in ["default", "time", "progress"] {
            let values: [String: SettingsValue] = ["trayIconStyle": .string(style)]
            let running = makeDescriptor(values: values, paused: false)
            let paused = makeDescriptor(values: values, paused: true)
            guard case .icon(let isPaused, _, _) = paused.appearance else {
                try fail("the paused icon must be the plain mark (\(style))")
            }
            try expectTrue(isPaused)
            try expectTrue(running.appearance != paused.appearance,
                           "the icon must change when breaks are paused (\(style))")
        }
        // The planner is the source of the state: the icon changes with the
        // pause itself, not with a later refresh.
        let store = SettingsStore(url: URL(fileURLWithPath: "/dev/null/unused.json"), loadNow: false)
        store.applyForTesting(DefaultSettings.values)
        let planner = BreaksPlanner(clock: ManualClock(), settings: store)
        planner.nextBreak()
        try expectFalse(TrayIconDescriptor(planner: planner, settings: store, darkAppearance: false).paused)
        planner.pause(1)
        let descriptor = TrayIconDescriptor(planner: planner, settings: store, darkAppearance: false)
        try expectTrue(descriptor.paused)
        guard case .icon(let isPaused, _, _) = descriptor.appearance else {
            try fail("a paused planner must show the paused mark")
        }
        try expectTrue(isPaused)
        planner.resume()
        try expectFalse(TrayIconDescriptor(planner: planner, settings: store, darkAppearance: false).paused)
    }
}
