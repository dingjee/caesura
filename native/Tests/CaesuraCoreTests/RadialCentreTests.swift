import Foundation
import CaesuraCore

/// The eased centre of the radial reveal: it follows the pointer by frame
/// time, so a rapid move glides the wave instead of teleporting it — the same
/// way while it opens and while it closes, and whatever the power state of
/// the machine is.
enum RadialCentreTests {
    static func registerAll() {
        TestRunner.register("radial centre: the centre starts where the wave was captured", startsAtTheCapturedCentre)
        TestRunner.register("radial centre: a frame eases towards the pointer by its own time", frameEasesByItsOwnTime)
        TestRunner.register("radial centre: the elapsed time decides, not the frame count", elapsedTimeDecidesNotFrameCount)
        TestRunner.register("radial centre: a rapid move neither jumps nor passes the pointer", rapidMoveNeitherJumpsNorPasses)
        TestRunner.register("radial centre: a reversed pointer keeps the centre continuous", reversedPointerKeepsTheCentreContinuous)
        TestRunner.register("radial centre: a resting pointer is reached exactly", restingPointerIsReachedExactly)
        TestRunner.register("radial centre: a clock that stands still moves nothing", standingClockMovesNothing)
        TestRunner.register("radial centre: the wave still covers every corner from an eased centre", easedCentreStillCoversEveryCorner)
    }

    // MARK: The start of a wave

    /// The wave is captured with the pointer of the moment, and the first
    /// frame has no frame before it to measure: it holds that centre, so the
    /// hidden mask of the wave and its first frame are the same picture.
    static func startsAtTheCapturedCentre() throws {
        let captured = GlobalPoint(x: 120, y: 240)
        var centre = RadialRevealCentre(point: captured)
        try expectEqual(centre.point, captured)
        centre.advance(towards: GlobalPoint(x: 1_200, y: 900), elapsedMillis: 0)
        try expectEqual(centre.point, captured)
    }

    // MARK: One frame

    /// One frame covers a share of the distance that is still left, and that
    /// share follows from the time the frame took: a longer frame covers more
    /// of what is left than a shorter one, and no frame of a wave jumps.
    static func frameEasesByItsOwnTime() throws {
        let origin = GlobalPoint(x: 100, y: 100)
        let target = GlobalPoint(x: 900, y: 500)
        let whole = distance(origin, target)
        var centre = RadialRevealCentre(point: origin)
        let afterOneFrame = centre.advance(towards: target, elapsedMillis: 16)
        let covered = distance(origin, afterOneFrame)
        try expectTrue(covered > 0, "a frame that took time must move the centre")
        try expectTrue(covered < whole * 0.2,
                       "a 16 ms frame must ease, not jump (covered \(covered) of \(whole))")
        try expectTrue(onSegment(afterOneFrame, origin, target),
                       "the centre must stay on the way to the pointer")
        // The share is the share of the core: the distance that is left
        // shrinks by the same factor on every frame of the same length.
        let expected = whole * RadialRevealCentre.share(elapsedMillis: 16)
        try expectTrue(abs(covered - expected) < 1e-9,
                       "a frame must cover the share its own time asks for (covered \(covered), expected \(expected))")
        var slow = RadialRevealCentre(point: origin)
        var quick = RadialRevealCentre(point: origin)
        let slowCovered = distance(origin, slow.advance(towards: target, elapsedMillis: 48))
        let quickCovered = distance(origin, quick.advance(towards: target, elapsedMillis: 8))
        try expectTrue(slowCovered > covered && covered > quickCovered,
                       "the time of the frame decides how far the centre gets")
    }

    // MARK: Frame time, not frame count

    /// The same elapsed time lands on the same centre however it is cut into
    /// frames: 30 frames of 16 ms, 10 of 48 ms, 4 of 120 ms, one long frame
    /// or an uneven cut all end in the same place. The wave is eased by the
    /// time a frame took, never by how often the timer happened to fire.
    static func elapsedTimeDecidesNotFrameCount() throws {
        let origin = GlobalPoint(x: 100, y: 50)
        let target = GlobalPoint(x: 800, y: -300)
        let whole = distance(origin, target)
        func easedCentre(after frames: [Int64]) -> GlobalPoint {
            var centre = RadialRevealCentre(point: origin)
            for frame in frames { centre.advance(towards: target, elapsedMillis: frame) }
            return centre.point
        }
        let reference = easedCentre(after: [480])
        try expectTrue(distance(origin, reference) > 0 && distance(reference, target) > 0,
                       "the reference run must still be on its way")
        let cuts: [[Int64]] = [
            Array(repeating: 16, count: 30),
            Array(repeating: 48, count: 10),
            Array(repeating: 120, count: 4),
            [480],
            [1, 479],
            [200, 280]
        ]
        for frames in cuts {
            let point = easedCentre(after: frames)
            let off = distance(point, reference)
            try expectTrue(off < 1e-6,
                           "\(frames.count) frames of 480 ms must land on the same centre (off by \(off))")
        }
        // The easing leads with its longer step and settles: half of the
        // time has covered more than half of the way. A linear follow would
        // sit exactly in the middle, a sluggish one far behind it.
        let halfway = easedCentre(after: [240])
        try expectTrue(distance(origin, halfway) > whole / 2,
                       "half of the time must cover more than half of the way")
    }

    // MARK: A rapid move

    /// A flick across the desktop never jumps and never passes the pointer:
    /// every frame moves the centre by a small share of what is left, the
    /// centre only ever gets closer, and it stays on the stretch between
    /// where it started and where the pointer is.
    static func rapidMoveNeitherJumpsNorPasses() throws {
        let origin = GlobalPoint(x: 400, y: 300)
        let target = GlobalPoint(x: -1_600, y: 1_400)
        var centre = RadialRevealCentre(point: origin)
        var previous = origin
        var leftBefore = distance(origin, target)
        for _ in 0..<120 {
            let point = centre.advance(towards: target, elapsedMillis: 16)
            let step = distance(previous, point)
            let left = distance(point, target)
            try expectTrue(step <= max(leftBefore * 0.2, RadialRevealCentre.restDistance) + 1e-9,
                           "a 16 ms frame must never jump (moved \(step) of \(leftBefore))")
            try expectTrue(step <= leftBefore + 1e-9, "the centre must never pass the pointer")
            try expectTrue(left <= leftBefore + 1e-9, "the centre must only get closer to the pointer")
            try expectTrue(onSegment(point, origin, target),
                           "the centre must stay on the way to the pointer")
            previous = point
            leftBefore = left
        }
        // Two seconds of frames absorb the flick completely.
        try expectEqual(centre.point, target)
    }

    /// The pointer is flicked away and back while the centre is on its way:
    /// the reversal moves the centre by one frame, never by a jump, and the
    /// centre never leaves the stretch between the two pointer positions.
    static func reversedPointerKeepsTheCentreContinuous() throws {
        let start = GlobalPoint(x: 200, y: 200)
        let away = GlobalPoint(x: 1_400, y: 900)
        var centre = RadialRevealCentre(point: start)
        var previous = start
        var target = away
        var furthest = 0.0
        for frame in 0..<120 {
            if frame == 20 { target = start } // the pointer is flicked back
            let leftBefore = distance(previous, target)
            let point = centre.advance(towards: target, elapsedMillis: 16)
            let step = distance(previous, point)
            try expectTrue(step <= max(leftBefore * 0.2, RadialRevealCentre.restDistance) + 1e-9,
                           "frame \(frame) moved the centre by \(step) of \(leftBefore)")
            try expectTrue(onSegment(point, start, away),
                           "the centre must stay between the two pointer positions")
            furthest = max(furthest, distance(start, point))
            previous = point
        }
        try expectTrue(furthest > 100, "the centre must have followed the pointer away first")
        try expectEqual(centre.point, start, "the centre comes back to where the pointer is")
    }

    // MARK: Rest

    /// A pointer that stands still is reached exactly — no endless chase of
    /// the last fraction of a point — and the centre stays there.
    static func restingPointerIsReachedExactly() throws {
        let origin = GlobalPoint(x: 0, y: 0)
        let target = GlobalPoint(x: 5_600, y: -3_200) // two displays away
        var centre = RadialRevealCentre(point: origin)
        var frames = 0
        while centre.point != target && frames < 1_000 {
            centre.advance(towards: target, elapsedMillis: 16)
            frames += 1
        }
        try expectTrue(frames * 16 <= 2_000,
                       "a resting pointer must be reached within two seconds (took \(frames * 16) ms)")
        try expectEqual(centre.point, target)
        for _ in 0..<10 { centre.advance(towards: target, elapsedMillis: 16) }
        try expectEqual(centre.point, target, "a centre at rest stays at rest")
    }

    /// A frame that took no time moves nothing — and neither does a clock
    /// that steps back, nor a pointer that is already where the centre is.
    static func standingClockMovesNothing() throws {
        let origin = GlobalPoint(x: 10, y: 10)
        var centre = RadialRevealCentre(point: origin)
        let far = GlobalPoint(x: 5_000, y: 5_000)
        centre.advance(towards: far, elapsedMillis: 0)
        try expectEqual(centre.point, origin)
        centre.advance(towards: far, elapsedMillis: -250)
        try expectEqual(centre.point, origin)
        centre.advance(towards: origin, elapsedMillis: 16)
        try expectEqual(centre.point, origin)
    }

    // MARK: The wave measured from an eased centre

    /// The covering radius is measured from the eased centre on every frame:
    /// however far the centre still is from the pointer, the wave reaches
    /// the last corner of every window at full progress.
    static func easedCentreStillCoversEveryCorner() throws {
        let targets = [
            GlobalRect(x: -1_920, y: -200, width: 1_280, height: 800),
            GlobalRect(x: 0, y: 0, width: 1_280, height: 800)
        ]
        let pointer = GlobalPoint(x: 3_000, y: 2_000)
        var centre = RadialRevealCentre(point: GlobalPoint(x: -640, y: 400))
        // The pointer is flicked to the far side in the middle of the wave.
        let eased = centre.advance(towards: pointer, elapsedMillis: 120)
        try expectTrue(eased != pointer, "the centre is still on its way to the pointer")
        let plan = RadialRevealPlan(origin: eased, targets: targets)
        for target in targets {
            for corner in [GlobalRect.Corner.topLeft, .topRight, .bottomLeft, .bottomRight] {
                let reach = eased.distance(toCorner: corner, of: target)
                try expectEqual(RadialReveal.alpha(distance: reach, radius: plan.radius,
                                                   feather: plan.feather), 1,
                                "the corner \(corner) must be fully shown from the eased centre")
            }
        }
    }

    // MARK: Helpers

    /// The distance between two points of the desktop.
    private static func distance(_ a: GlobalPoint, _ b: GlobalPoint) -> Double {
        let dx = b.x - a.x
        let dy = b.y - a.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// True when `point` lies on the stretch between `a` and `b`.
    private static func onSegment(_ point: GlobalPoint, _ a: GlobalPoint,
                                  _ b: GlobalPoint) -> Bool {
        let whole = distance(a, b)
        guard whole > 0 else { return point == a }
        return distance(a, point) + distance(point, b) <= whole + 1e-9
    }
}
