import Foundation
import CaesuraCore

/// The shared tween tokens and the radial reveal geometry: the curve of every
/// transition and the reach of the wave that opens a break.
enum MotionTests {
    static func registerAll() {
        TestRunner.register("motion: the curve starts at zero and ends at one", curveEndpoints)
        TestRunner.register("motion: the curve clamps outside its range", curveClamping)
        TestRunner.register("motion: the curve never goes back", curveIsMonotonic)
        TestRunner.register("motion: the ripple wave rises and lands gently", rippleWaveIsGentleAtItsEnds)
        TestRunner.register("motion: the wave reaches every corner of every window", waveCoversEveryCorner)
        TestRunner.register("motion: the wave reaches a pointer outside the windows", waveCoversAnOutsidePointer)
        TestRunner.register("motion: a hidden wave shows nothing", hiddenWaveIsClear)
        TestRunner.register("motion: the soft edge of the wave is wide", softEdgeIsWide)
        TestRunner.register("motion: the soft edge of the wave is smooth", softEdgeIsSmooth)
        TestRunner.register("motion: the wave of a break is calmer than small feedback", revealDurationIsCalm)
        TestRunner.register("motion: the reveal duration is clamped, never rewritten", revealDurationIsClamped)
        TestRunner.register("motion: an unsafe reveal duration falls back to the default", revealDurationFallsBack)
        TestRunner.register("motion: the dismissal keeps its share of the opening wave", revealExitShare)
    }

    // MARK: The curve

    /// The endpoints are exact: a transition that starts at zero and ends at
    /// one never lands beside it.
    static func curveEndpoints() throws {
        for curve in [TransitionCurve.entering, .exiting, .standard, .ripple] {
            try expectEqual(curve.value(at: 0), 0, "the curve \(curve) must start at exactly 0")
            try expectEqual(curve.value(at: 1), 1, "the curve \(curve) must end at exactly 1")
        }
    }

    /// A raw elapsed fraction outside [0,1] is clamped, never extrapolated.
    static func curveClamping() throws {
        let curve = TransitionCurve.entering
        try expectEqual(curve.value(at: -3), 0)
        try expectEqual(curve.value(at: 7), 1)
        try expectEqual(curve.value(at: -3), curve.value(at: 0))
        try expectEqual(curve.value(at: 7), curve.value(at: 1))
    }

    /// The curve only ever moves forward: the wave never goes back.
    static func curveIsMonotonic() throws {
        for curve in [TransitionCurve.entering, .exiting, .standard, .ripple] {
            var previous = -1.0
            for step in 0...100 {
                let value = curve.value(at: Double(step) / 100)
                try expectTrue(value >= previous, "the curve \(curve) went back at \(step)")
                previous = value
            }
        }
    }

    /// The dedicated ripple tween moves gently at both ends: in the first
    /// tenth of the wave only a small fraction of the radius has grown (no
    /// burst out of the origin) and in the last tenth only a small fraction
    /// is left to collapse (no abrupt vanish). The shapes the wave used
    /// before moved fast exactly at these ends, so a regression back to
    /// them fails here.
    static func rippleWaveIsGentleAtItsEnds() throws {
        let ripple = TransitionCurve.ripple
        let atStart = ripple.value(at: 0.1)
        let nearEnd = ripple.value(at: 0.9)
        try expectTrue(atStart > 0 && atStart < 0.1,
                       "the wave must rise gently from the origin (reached \(atStart) at a tenth)")
        try expectTrue(nearEnd < 1 && nearEnd > 0.9,
                       "the wave must settle gently into its end (left \(1 - nearEnd) at a tenth)")
        try expectTrue(TransitionCurve.entering.value(at: 0.1) > atStart,
                       "the old entering shape burst at its start; ripple must be gentler")
        try expectTrue(TransitionCurve.exiting.value(at: 0.9) < nearEnd,
                       "the old exiting shape vanished abruptly at its end; ripple must be gentler")
    }

    // MARK: The wave

    /// The wave reaches the furthest corner of every window it opens, even
    /// when the windows sit at negative coordinates or with a gap between
    /// them: at the end of the reveal every pixel of every window is shown.
    static func waveCoversEveryCorner() throws {
        let targets = [
            GlobalRect(x: -1_920, y: -200, width: 1_280, height: 800),
            GlobalRect(x: 0, y: 0, width: 1_280, height: 800)
        ]
        let origin = GlobalPoint(x: -640, y: 400)
        let plan = RadialRevealPlan(origin: origin, targets: targets)
        for target in targets {
            for corner in [GlobalRect.Corner.topLeft, .topRight, .bottomLeft, .bottomRight] {
                let distance = origin.distance(toCorner: corner, of: target)
                try expectTrue(distance <= plan.radius,
                               "the corner \(corner) at \(distance) is outside the wave (\(plan.radius))")
                try expectEqual(RadialReveal.alpha(distance: distance, radius: plan.radius,
                                                    feather: plan.feather), 1,
                                "the corner \(corner) must be fully shown")
            }
        }
    }

    /// The pointer may sit outside every window: the wave still reaches the
    /// last corner of the last display.
    static func waveCoversAnOutsidePointer() throws {
        let target = GlobalRect(x: 100, y: 100, width: 400, height: 300)
        let origin = GlobalPoint(x: -2_000, y: -1_000)
        let plan = RadialRevealPlan(origin: origin, targets: [target])
        let furthest = origin.furthestCornerDistance(of: target)
        try expectTrue(furthest > 0)
        try expectEqual(plan.radius, furthest + plan.feather)
        try expectEqual(RadialReveal.alpha(distance: furthest, radius: plan.radius,
                                            feather: plan.feather), 1)
        // Beyond the wave nothing is shown.
        try expectEqual(RadialReveal.alpha(distance: plan.radius + 1, radius: plan.radius,
                                            feather: plan.feather), 0)
    }

    /// The hidden endpoint is exact: at radius 0 the wave shows nothing, not
    /// even at its own origin.
    static func hiddenWaveIsClear() throws {
        let plan = RadialRevealPlan(origin: GlobalPoint(x: 10, y: 10),
                                    targets: [GlobalRect(x: 0, y: 0, width: 100, height: 100)])
        try expectEqual(RadialReveal.radius(at: 0, plan: plan), 0)
        try expectEqual(RadialReveal.alpha(distance: 0, radius: 0, feather: plan.feather), 0)
        try expectEqual(RadialReveal.alpha(distance: 50, radius: 0, feather: plan.feather), 0)
    }

    // MARK: The soft edge

    /// The soft edge is wide: it is a share of the reach of the wave, so the
    /// blurred material fades in over a broad band. It never gets narrower
    /// than the edge the wave used before and never wider than the band a
    /// very large display may spend the whole wave in.
    static func softEdgeIsWide() throws {
        // A break window of 1632×918 (85 % of a 1920×1080 display) with the
        // pointer in its middle: the wave reaches about 935 points.
        let target = GlobalRect(x: 0, y: 0, width: 1632, height: 918)
        let origin = GlobalPoint(x: 816, y: 459)
        let plan = RadialRevealPlan(origin: origin, targets: [target])
        let reach = origin.furthestCornerDistance(of: target)
        try expectTrue(plan.feather >= reach * 0.15,
                       "the soft edge must be a wide band (\(plan.feather) for a reach of \(reach))")
        try expectTrue(plan.feather >= RadialRevealPlan.minimumFeather,
                       "the soft edge must never be narrower than before")
        try expectTrue(plan.feather <= RadialRevealPlan.maximumFeather,
                       "the soft edge must stay inside its upper bound")
        try expectEqual(plan.radius, reach + plan.feather)
        // A small window keeps a readable edge...
        let small = RadialRevealPlan(origin: GlobalPoint(x: 100, y: 75),
                                     targets: [GlobalRect(x: 0, y: 0, width: 200, height: 150)])
        try expectEqual(small.feather, RadialRevealPlan.minimumFeather)
        // ...and a very large one does not spend the whole wave inside the
        // fade.
        let huge = RadialRevealPlan(origin: GlobalPoint(x: 3000, y: 2000),
                                    targets: [GlobalRect(x: 0, y: 0, width: 6000, height: 4000)])
        try expectEqual(huge.feather, RadialRevealPlan.maximumFeather)
        // An explicit feather still wins: the plan is the contract of the
        // wave, not a guess.
        let explicit = RadialRevealPlan(origin: origin, targets: [target], feather: 64)
        try expectEqual(explicit.feather, 64)
        try expectEqual(explicit.radius, reach + 64)
    }

    /// The soft edge is smooth: the alpha is at rest at both ends of the
    /// band — no kink where the opaque interior meets the fade and none
    /// where the fade reaches the clear exterior — and the middle of the
    /// band is the middle of the range. A straight line would show 0.95 and
    /// 0.05 five percent inside the band.
    static func softEdgeIsSmooth() throws {
        let radius = 300.0
        let feather = 120.0
        func alpha(_ distance: Double) -> Double {
            RadialReveal.alpha(distance: distance, radius: radius, feather: feather)
        }
        try expectEqual(alpha(radius - feather), 1)
        try expectEqual(alpha(radius), 0)
        try expectTrue(alpha(radius - feather * 0.95) > 0.97,
                       "the fade must start at rest (got \(alpha(radius - feather * 0.95)))")
        try expectTrue(alpha(radius - feather * 0.05) < 0.03,
                       "the fade must end at rest (got \(alpha(radius - feather * 0.05)))")
        try expectTrue(abs(alpha(radius - feather * 0.5) - 0.5) < 0.02,
                       "the middle of the band must be the middle of the range")
        // The fade never goes back: from the outer rim towards the interior
        // the alpha only grows.
        var previous = 0.0
        for step in 0...100 {
            let value = alpha(radius - feather * Double(step) / 100)
            try expectTrue(value >= previous, "the soft edge went back at \(step)")
            previous = value
        }
        // The wave emerges: while its radius is still inside the band, the
        // centre is not opaque yet — it fades in with the wave.
        let early = RadialReveal.alpha(distance: 0, radius: 60, feather: 120)
        try expectTrue(early > 0 && early < 1, "the wave must emerge softly (got \(early))")
    }

    // MARK: The duration of the wave

    /// The opening wave is the calmest transition of the app: it is longer
    /// than the wave used to be (900 ms) and far longer than the small
    /// feedback of the menu bar, and the tokens of the app carry the very
    /// same default the settings do.
    static func revealDurationIsCalm() throws {
        try expectTrue(BreakRevealTiming.defaultMillis > 900,
                       "the default wave must be longer than the 900 ms it used to take")
        try expectTrue(BreakRevealTiming.defaultMillis > TransitionTokens.smallFeedbackMillis * 4)
        try expectEqual(TransitionTokens.breakEntryMillis, BreakRevealTiming.defaultMillis)
        try expectEqual(TransitionTokens.breakExitMillis,
                        BreakRevealTiming.exitMillis(forEntryMillis: BreakRevealTiming.defaultMillis))
        let store = SettingsStore(url: URL(fileURLWithPath: "/dev/null/unused.json"), loadNow: false)
        store.applyForTesting(DefaultSettings.values)
        try expectEqual(BreakRevealTiming.millis(settings: store), BreakRevealTiming.defaultMillis,
                        "a fresh profile must use the default duration")
        try expectEqual(BreakRevealTiming.exitMillis(settings: store),
                        BreakRevealTiming.exitMillis(forEntryMillis: BreakRevealTiming.defaultMillis))
    }

    /// A duration outside the range of the slider is clamped when it is read;
    /// the stored value itself is never rewritten (advanced JSON users keep
    /// what they wrote).
    static func revealDurationIsClamped() throws {
        try expectEqual(BreakRevealTiming.millis(raw: 2_400), 2_400)
        try expectEqual(BreakRevealTiming.millis(raw: 10), BreakRevealTiming.minimumMillis)
        try expectEqual(BreakRevealTiming.millis(raw: 900_000), BreakRevealTiming.maximumMillis)

        let store = SettingsStore(url: URL(fileURLWithPath: "/dev/null/unused.json"), loadNow: false)
        store.applyForTesting(DefaultSettings.values.merging([BreakRevealTiming.settingKey: .int(9_000)]) { _, new in new })
        try expectEqual(BreakRevealTiming.millis(settings: store), BreakRevealTiming.maximumMillis)
        try expectEqual(store.getMillis(BreakRevealTiming.settingKey), 9_000,
                        "reading must never rewrite the stored value")
    }

    /// An unsafe stored value (wrong type, not a positive number) falls back
    /// to the default, the same way every other duration does.
    static func revealDurationFallsBack() throws {
        let dir = SettingsStoreTests.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("config.json")
        for unsafe in ["\"slow\"", "-5", "0"] {
            try "{\"breakRevealDuration\":\(unsafe)}".write(to: url, atomically: true, encoding: .utf8)
            let store = SettingsStore(url: url)
            try expectEqual(BreakRevealTiming.millis(settings: store), BreakRevealTiming.defaultMillis,
                            "an unsafe duration (\(unsafe)) must fall back to the default")
        }
    }

    /// The dismissal keeps the share of the opening wave it always had
    /// (700 ms of 900 ms) and never closes faster than the small feedback of
    /// the app.
    static func revealExitShare() throws {
        try expectEqual(BreakRevealTiming.exitMillis(forEntryMillis: 900), 700,
                        "the durations the wave had before it became adjustable")
        let slow = BreakRevealTiming.exitMillis(forEntryMillis: BreakRevealTiming.defaultMillis)
        try expectTrue(slow < BreakRevealTiming.defaultMillis,
                       "the wave must leave a little faster than it arrives")
        try expectTrue(slow > 700,
                       "a longer wave must leave more slowly than the old 700 ms tail")
        try expectEqual(BreakRevealTiming.exitMillis(forEntryMillis: BreakRevealTiming.minimumMillis),
                        BreakRevealTiming.minimumExitMillis,
                        "a very short wave never closes faster than the small feedback")
    }
}
