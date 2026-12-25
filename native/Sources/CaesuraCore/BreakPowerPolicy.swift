import Foundation

/// One decision for all displays. Use the poem's actual envelope, including
/// the longer reading time of a complete poem. Times are relative to show().
public struct BreakPowerPolicy {
    public struct Frame: Equatable {
        public let black: Double
        public let hideContent: Bool
        public let sleep: Bool
    }

    public static func eligible(enabled: Bool, onBattery: Bool, lowPower: Bool) -> Bool {
        enabled && onBattery && lowPower
    }

    private let timeline: PoemTimeline
    private let mini: Bool
    private let duration: Int64
    private var lastActivity: Int64?
    private var darkSince: Int64?

    public init(mini: Bool, duration: Int64, timeline: PoemTimeline) {
        self.mini = mini
        self.duration = duration
        self.timeline = timeline
    }

    public mutating func frame(elapsed: Int64, active: Bool, input: Bool,
                               hovering: Bool, reduceMotion: Bool) -> Frame {
        if input { lastActivity = elapsed }
        let fade = timeline.fadeOutMillis
        let remaining = timeline.totalMillis - elapsed
        let black: Double
        if !active || elapsed < 0 {
            black = 0
        } else if remaining <= 0 {
            black = 1
        } else if reduceMotion || remaining >= fade {
            black = 0
        } else {
            black = 1 - Double(remaining) / Double(fade)
        }
        // A pointer already parked over the poem when the break opened
        // isn't a reading gesture. After input, honour a sustained hover.
        let reading = lastActivity.map { hovering || elapsed - $0 < 3000 } ?? false
        let hide = black > 0 && !reading
        if hide && black == 1 {
            if darkSince == nil { darkSince = elapsed }
        } else {
            darkSince = nil
        }
        // Allow an interrupted fade to settle. Avoid a sleep/wake round trip
        // when almost no time remains.
        let sleep = !mini && duration - elapsed > 3000 &&
            darkSince.map { elapsed - $0 >= 400 } == true
        return Frame(black: black, hideContent: hide, sleep: sleep)
    }
}
