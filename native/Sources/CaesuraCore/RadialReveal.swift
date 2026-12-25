import Foundation

/// A point in the shared global desktop space: the same coordinate system
/// every display of the machine lives in (on macOS, `NSScreen.frame`).
/// All break windows of one break share ONE origin — the cursor captured
/// once at presentation — so a single wave crosses display boundaries
/// instead of restarting on each screen.
public struct GlobalPoint: Equatable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// The distance from this point to a corner of `rect`.
    public func distance(toCorner corner: GlobalRect.Corner, of rect: GlobalRect) -> Double {
        let corner = rect.corner(corner)
        let dx = corner.x - x
        let dy = corner.y - y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// The distance from this point to the furthest corner of `rect`.
    public func furthestCornerDistance(of rect: GlobalRect) -> Double {
        max(distance(toCorner: .topLeft, of: rect),
            max(distance(toCorner: .topRight, of: rect),
                max(distance(toCorner: .bottomLeft, of: rect),
                    distance(toCorner: .bottomRight, of: rect))))
    }
}

/// A rectangle of one target surface (one break window) in the shared global
/// desktop space. Negative origins and displays that sit far apart are
/// ordinary values here — only the distances matter.
public struct GlobalRect: Equatable {
    public enum Corner {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func corner(_ corner: Corner) -> GlobalPoint {
        switch corner {
        case .topLeft: return GlobalPoint(x: x, y: y + height)
        case .topRight: return GlobalPoint(x: x + width, y: y + height)
        case .bottomLeft: return GlobalPoint(x: x, y: y)
        case .bottomRight: return GlobalPoint(x: x + width, y: y)
        }
    }
}

/// The plan of one radial break reveal: the shared origin, the radius the
/// reveal reaches at full progress and the width of its soft edge.
///
/// `radius` is the distance from the origin to the furthest corner of every
/// participating window plus the feather margin, so at full progress the
/// soft edge ends exactly past the last corner — every pixel of every window
/// is fully revealed with no dimmed corner left.
///
/// The soft edge is wide on purpose. It is a share of the reach of the wave
/// (a sixth of it), so the blurred material behind the break fades in over a
/// broad band instead of a hard rim, and the band keeps the same proportion
/// on every display. It never falls below `minimumFeather` (the edge the
/// wave used before) and never grows beyond `maximumFeather`, so a small
/// window keeps a readable edge and a very large one does not spend the
/// whole wave inside the fade.
public struct RadialRevealPlan: Equatable {
    public let origin: GlobalPoint
    public let radius: Double
    public let feather: Double

    /// The share of the reach of the wave that the soft edge occupies.
    public static let featherShare: Double = 0.16
    /// The narrowest soft edge, in points: the edge the wave used before.
    public static let minimumFeather: Double = 48
    /// The widest soft edge, in points.
    public static let maximumFeather: Double = 240

    /// Builds the plan for one break: `targets` are the frames (in the
    /// shared global space) of every window that participates in the wave.
    ///
    /// The width of the soft edge follows the reach of the wave, unless an
    /// explicit `feather` is given.
    public init(origin: GlobalPoint, targets: [GlobalRect],
                feather: Double? = nil) {
        self.origin = origin
        let furthest = targets.map { origin.furthestCornerDistance(of: $0) }.max() ?? 0
        self.feather = feather ?? RadialRevealPlan.feather(forReach: furthest)
        self.radius = furthest + self.feather
    }

    /// The width of the soft edge of a wave that reaches `reach` points.
    public static func feather(forReach reach: Double) -> Double {
        min(max(reach * featherShare, minimumFeather), maximumFeather)
    }
}

/// The radial reveal itself: how the shared eased progress maps onto the
/// mask radius, and how a mask radius maps onto an alpha value.
///
/// The mask alpha follows a smooth edge: fully opaque at and inside
/// `radius - feather`, falling along the curve of `softEdge` to fully clear
/// at `radius`. That makes both endpoints exact: at progress 0 the radius is
/// 0, so even the origin pixel is clear (the window never flashes an
/// unmasked frame); at progress 1 the radius is `plan.radius`, so the
/// furthest corner — which sits exactly `feather` inside the radius — is
/// fully opaque (no dimmed final corner).
public enum RadialReveal {
    /// The mask radius at the given eased progress.
    public static func radius(at progress: Double, plan: RadialRevealPlan) -> Double {
        plan.radius * min(max(progress, 0), 1)
    }

    /// The mask alpha at `distance` from the origin for a mask of `radius`
    /// with a soft edge of `feather`.
    public static func alpha(distance: Double, radius: Double, feather: Double) -> Double {
        guard radius > 0 else { return 0 }
        if feather <= 0 {
            return distance <= radius ? 1 : 0
        }
        return softEdge((radius - distance) / feather)
    }

    /// The smooth profile of the soft edge.
    ///
    /// `t` runs from 1 at the inner rim of the edge (the opaque interior) to
    /// 0 at its outer rim (the clear exterior). The curve starts and ends at
    /// rest, so the transition has no kink where the opaque interior meets
    /// the fade and none where the fade reaches the clear exterior: the edge
    /// reads as one gradual, blurred transition instead of a rim.
    public static func softEdge(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return x * x * (3 - 2 * x)
    }
}

/// Exponential smoothing in desktop points. The time constant keeps the
/// response consistent across frame rates, including a mid-entry reversal.
public struct RadialRevealCentre: Equatable {
    /// How long the centre takes to cover about 63 % of the distance to the
    /// pointer — the time constant of the easing. A frame of 16 ms covers a
    /// tenth of what is left, so a flick is absorbed in about half a second:
    /// calm, and still quick enough to follow a pointer that moves.
    public static let timeConstantMillis: Double = 150
    /// The distance below which the centre lands on the pointer, in points:
    /// half a point, or one pixel at 2x scale.
    public static let restDistance: Double = 0.5

    /// The centre of the wave right now.
    public private(set) var point: GlobalPoint

    public init(point: GlobalPoint) {
        self.point = point
    }

    /// The share of the distance still left that a frame of `elapsedMillis`
    /// covers: 0 while no time passed (a clock that stands still — or steps
    /// back — moves nothing) and never more than all of it.
    public static func share(elapsedMillis: Int64) -> Double {
        guard elapsedMillis > 0 else { return 0 }
        return 1 - exp(-Double(elapsedMillis) / timeConstantMillis)
    }

    /// Eases the centre towards `target` by the time this frame took and
    /// returns the new centre.
    @discardableResult
    public mutating func advance(towards target: GlobalPoint,
                                 elapsedMillis: Int64) -> GlobalPoint {
        let share = RadialRevealCentre.share(elapsedMillis: elapsedMillis)
        guard share > 0 else { return point }
        let dx = target.x - point.x
        let dy = target.y - point.y
        let left = (dx * dx + dy * dy).squareRoot()
        // A frame long enough to cover everything, or a centre that is
        // already as good as there: land on the pointer itself, so no
        // rounding residue is left behind.
        if share >= 1 || left <= RadialRevealCentre.restDistance {
            point = target
            return point
        }
        point = GlobalPoint(x: point.x + dx * share, y: point.y + dy * share)
        return point
    }
}
