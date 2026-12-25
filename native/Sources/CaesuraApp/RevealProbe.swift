import AppKit
import SwiftUI
import CaesuraCore

/// Opt-in probe of the radial reveal of the break window (development only).
///
/// The probe drives the **real** driver with an injected pointer and an
/// injected clock, on windows that are never ordered in: nothing shows,
/// nothing is activated, and the mouse of the user is never moved. It checks
/// the rules the reveal has to keep:
///
/// - the centre of the wave is the pointer, read once per frame and eased
///   towards it by the time that frame took — a rapid move glides the centre
///   instead of teleporting it — and the covering radius is measured from
///   that centre,
/// - the wave follows the pointer while it runs — entering and leaving
///   again — and a dismissal in the middle of the entry keeps the centre
///   where the entry had it,
/// - the wave stops reading the pointer once it settled (an idle break
///   costs nothing),
/// - Reduced Motion answers with a plain fade and never reads the pointer,
/// - a wave that is cancelled or discarded never calls back into the break.
enum RevealProbe {
    /// Runs the probe and returns its checks.
    @MainActor
    static func run() -> [String: Any] {
        guard let screen = AppPaths.isIsolatedRun ? SecondaryDisplay.screen : NSScreen.main else {
            return ["measured": false, "reason": "no display"]
        }
        /// The pointer of the probe: it never touches the real mouse.
        var pointer = NSPoint(x: 120, y: 240)
        var samples = 0
        let pointerProvider: () -> NSPoint = {
            samples += 1
            return pointer
        }
        /// The clock of the probe: the frames of the wave are deterministic.
        var clock: Int64 = 0

        let frame = NSRect(x: screen.frame.minX, y: screen.frame.minY, width: 640, height: 420)
        let targetFrames = [GlobalRect(x: frame.origin.x, y: frame.origin.y,
                                       width: frame.width, height: frame.height)]

        /// How far `point` lies from `from`, as a share of the whole way to
        /// `to`: 0 at `from`, 1 at `to`.
        func shareOfTheWay(_ point: GlobalPoint, from: GlobalPoint,
                           to: GlobalPoint) -> Double {
            let whole = hypot(to.x - from.x, to.y - from.y)
            guard whole > 0 else { return 0 }
            return hypot(point.x - from.x, point.y - from.y) / whole
        }
        /// True when `point` is where the easing of the core puts a centre
        /// that started at `from` and is `elapsed` milliseconds on its way to
        /// `to`: the driver may not drift from the core.
        func isEased(_ point: GlobalPoint?, from: GlobalPoint, to: GlobalPoint,
                     elapsedMillis elapsed: Int64) -> Bool {
            guard let point else { return false }
            var reference = RadialRevealCentre(point: from)
            let expected = reference.advance(towards: to, elapsedMillis: elapsed)
            return abs(point.x - expected.x) < 1e-9 && abs(point.y - expected.y) < 1e-9
        }

        // MARK: The entry eases after the pointer and stops when it settled

        let captured = GlobalPoint(x: pointer.x, y: pointer.y)
        let entryWindow = BreakWindow(screen: screen, contentRect: frame,
                                      regularWindows: false, fullscreen: false)
        let entry = BreakRevealDriver(origin: captured,
                                      targetFrames: targetFrames,
                                      reduceMotion: false,
                                      regularWindows: false,
                                      pointer: pointerProvider,
                                      now: { clock })
        entry.attach(window: entryWindow, index: 0)
        entry.startEntry()
        let firstSample = entry.pointerSampleCount
        let firstOrigin = entry.lastOrigin

        // The pointer jumps: the next frame eases the centre towards it by
        // the time that frame took. The centre moves — it neither stays
        // behind nor lands on the pointer at once.
        pointer = NSPoint(x: 420, y: 360)
        let moved = GlobalPoint(x: pointer.x, y: pointer.y)
        clock += 16
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesAfterMove = entry.pointerSampleCount
        let originAfterMove = entry.lastOrigin
        let wayAfterMove = originAfterMove.map { shareOfTheWay($0, from: captured, to: moved) } ?? -1

        // The pointer rests: the centre keeps easing, frame after frame, and
        // lands on it exactly — while the wave is still opening.
        var restFrames = 0
        while entry.lastOrigin != moved && restFrames < 40 {
            clock += 100
            PoemProbe.pumpMainRunLoop(seconds: 0.08)
            restFrames += 1
        }
        let originAtRest = entry.lastOrigin

        // The wave runs out: the masks are removed and the timer stops.
        clock += 2_000
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let settled = entry.isSettled
        let maskRemoved = entryWindow.revealMaskTarget?.layer?.mask == nil
        let samplesWhenSettled = entry.pointerSampleCount
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesWhileIdle = entry.pointerSampleCount

        // MARK: The exit reads the pointer again and eases the same way

        var exitCompleted = false
        pointer = NSPoint(x: 300, y: 300)
        let exitStarted = entry.beginDismissal { exitCompleted = true }
        let samplesAtExitStart = entry.pointerSampleCount
        // No time passed since the last frame of the entry: the frame of the
        // reversal holds the centre of the entry — the wave never snaps onto
        // the pointer when it turns.
        let originAtExitStart = entry.lastOrigin

        // The pointer moves: one frame of the exit eases the centre towards
        // it exactly like a frame of the entry does.
        pointer = NSPoint(x: 200, y: 200)
        let exitTarget = GlobalPoint(x: pointer.x, y: pointer.y)
        clock += 16
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesDuringExit = entry.pointerSampleCount
        let originDuringExit = entry.lastOrigin
        let wayDuringExit = originDuringExit.map { shareOfTheWay($0, from: moved, to: exitTarget) } ?? -1
        clock += 2_000
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesAfterExit = entry.pointerSampleCount
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesAfterExitIdle = entry.pointerSampleCount
        let maskRemovedAfterTheExit = entryWindow.revealMaskTarget?.layer?.mask == nil

        // MARK: The reader's scroller is masked like every other pixel

        // The break window hosts the real reading viewport (the AppKit bridge)
        // and is never ordered in. The view tree is followed instead of a
        // guess: the scroll view and its scroller must be descendants of the
        // host the reveal mask sits on, so no second surface of the reader can
        // leak past the wave. The wave itself carries the mask onto that host
        // and the cancel of the wave takes it off again.
        let contentWindow = BreakWindow(screen: screen, contentRect: frame,
                                        regularWindows: false, fullscreen: false)
        let controller = PoemFocusController()
        let geometry = PoemFocusGeometry(centers: [100], hasWords: [true], rowUnit: 40, uniform: false)
        let hosted = NSHostingView(rootView: PoemScrollViewport(
            width: frame.width, height: frame.height,
            contentHeight: frame.height * 3,
            followOffset: nil, followAnchorY: nil,
            geometry: geometry, userScrolled: false, initialFraction: nil,
            focusController: controller, contentKey: "probe-scroller",
            tint: .white,
            content: { Color.clear }))
        contentWindow.setBreakContent(hosted)
        let contentDriver = BreakRevealDriver(
            origin: GlobalPoint(x: pointer.x, y: pointer.y),
            targetFrames: targetFrames, reduceMotion: false, regularWindows: false,
            pointer: pointerProvider, now: { clock })
        // The hidden mask is applied with the attach, before the window would
        // be ordered front — exactly like the break does it.
        contentDriver.attach(window: contentWindow, index: 0)
        let contentMaskDuringTheWave = contentWindow.revealMaskTarget?.layer?.mask != nil
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let scrollView = Self.findScrollView(in: hosted)
        let scrollerInsideTheMask: Bool = {
            guard let scrollView else { return false }
            let host = contentWindow.revealMaskTarget
            return Self.isDescendant(scrollView, of: host)
                && scrollView.verticalScroller.map({ Self.isDescendant($0, of: host) }) == true
        }()
        // The overlay presentation is accepted in the hosted tree with the
        // scroller subclass installed (the bridge probe asserts the drawing
        // separately); a demotion to the legacy style would reserve space and
        // shift the poem's measured width.
        scrollView?.scrollerStyle = .overlay
        let overlayScrollerAccepted = scrollView?.scrollerStyle == .overlay
            && scrollView?.verticalScroller is PoemScroller
        contentDriver.cancel()
        let contentMaskRemovedAfterCancel = contentWindow.revealMaskTarget?.layer?.mask == nil

        // MARK: A cancelled wave never calls back

        let cancelledWindow = BreakWindow(screen: screen, contentRect: frame,
                                          regularWindows: false, fullscreen: false)
        let cancelled = BreakRevealDriver(origin: GlobalPoint(x: pointer.x, y: pointer.y),
                                          targetFrames: targetFrames,
                                          reduceMotion: false,
                                          regularWindows: false,
                                          pointer: pointerProvider,
                                          now: { clock })
        cancelled.attach(window: cancelledWindow, index: 0)
        cancelled.startEntry()
        let samplesBeforeCancel = cancelled.pointerSampleCount
        cancelled.cancel()
        clock += 100
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let samplesAfterCancel = cancelled.pointerSampleCount

        var cancelledExitCompleted = false
        _ = cancelled.beginDismissal { cancelledExitCompleted = true }
        clock += 2_000
        PoemProbe.pumpMainRunLoop(seconds: 0.08)

        // MARK: A dismissal in the middle of the entry keeps the centre

        // The break is dismissed while its wave is still opening. The frame
        // of the reversal reads the pointer again and continues from the
        // centre the entry had reached: one more frame of easing, never a
        // jump onto the pointer.
        pointer = NSPoint(x: 200, y: 150)
        let reversalStart = GlobalPoint(x: pointer.x, y: pointer.y)
        let reversedWindow = BreakWindow(screen: screen, contentRect: frame,
                                         regularWindows: false, fullscreen: false)
        let reversed = BreakRevealDriver(origin: reversalStart,
                                         targetFrames: targetFrames,
                                         reduceMotion: false,
                                         regularWindows: false,
                                         pointer: pointerProvider,
                                         now: { clock })
        reversed.attach(window: reversedWindow, index: 0)
        reversed.startEntry()
        pointer = NSPoint(x: 520, y: 330)
        let reversalTarget = GlobalPoint(x: pointer.x, y: pointer.y)
        clock += 16
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let originBeforeReversal = reversed.lastOrigin
        let samplesBeforeReversal = reversed.pointerSampleCount

        var reversedExitCompleted = false
        clock += 16
        let reversalStarted = reversed.beginDismissal { reversedExitCompleted = true }
        let originAtReversal = reversed.lastOrigin
        let samplesAtReversal = reversed.pointerSampleCount
        let reversalFrom = originBeforeReversal ?? reversalStart
        let wayAtReversal = shareOfTheWay(originAtReversal ?? reversalStart,
                                          from: reversalFrom, to: reversalTarget)
        clock += 2_000
        PoemProbe.pumpMainRunLoop(seconds: 0.08)

        // MARK: Reduced Motion fades and never reads the pointer

        let calmWindow = BreakWindow(screen: screen, contentRect: frame,
                                     regularWindows: false, fullscreen: false)
        let calm = BreakRevealDriver(origin: GlobalPoint(x: pointer.x, y: pointer.y),
                                     targetFrames: targetFrames,
                                     reduceMotion: true,
                                     regularWindows: false,
                                     pointer: pointerProvider,
                                     now: { clock })
        let samplesBeforeCalm = samples
        calm.attach(window: calmWindow, index: 0)
        calm.startEntry()
        clock += 100
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let calmSamples = calm.pointerSampleCount
        let calmReads = samples - samplesBeforeCalm
        let calmMasked = calmWindow.revealMaskTarget?.layer?.mask != nil
        let calmAlpha = calmWindow.alphaValue
        clock += 2_000
        PoemProbe.pumpMainRunLoop(seconds: 0.08)
        let calmSettled = calm.isSettled
        let calmAlphaWhenSettled = calmWindow.alphaValue
        calm.cancel()

        let checks: [String: Any] = [
            "measured": true,
            "entrySampledThePointer": firstSample > 0,
            "entryReadThePointerOnce": firstSample == 1,
            "entryHeldTheCapturedCentre": firstOrigin == captured,
            "entryFollowedThePointer": samplesAfterMove > firstSample
                && wayAfterMove > 0 && wayAfterMove < 0.2,
            "entryEasedByFrameTime": isEased(originAfterMove, from: captured, to: moved,
                                             elapsedMillis: 16),
            "entryLandedOnThePointer": originAtRest == moved,
            "entrySettled": settled,
            "maskRemovedWhenSettled": maskRemoved,
            "noSamplingWhenSettled": samplesWhileIdle == samplesWhenSettled,
            "exitStarted": exitStarted,
            "exitReadThePointerAgain": samplesAtExitStart > samplesWhenSettled,
            "exitHeldTheCentreAtTheReversal": originAtExitStart == moved,
            "exitFollowedThePointer": samplesDuringExit > samplesAtExitStart
                && wayDuringExit > 0 && wayDuringExit < 0.2,
            "exitEasedByFrameTime": isEased(originDuringExit, from: moved, to: exitTarget,
                                            elapsedMillis: 16),
            "exitCompleted": exitCompleted,
            "noSamplingAfterTheExit": samplesAfterExitIdle == samplesAfterExit,
            "cancelledWaveStopsSampling": samplesAfterCancel == samplesBeforeCancel,
            "cancelledWaveNeverCallsBack": !cancelledExitCompleted,
            "maskRemovedAfterTheExit": maskRemovedAfterTheExit,
            "reversalStarted": reversalStarted,
            "reversalReadThePointerOnce": samplesAtReversal == samplesBeforeReversal + 1,
            "reversalKeptTheCentre": wayAtReversal > 0 && wayAtReversal < 0.2
                && isEased(originAtReversal, from: reversalFrom, to: reversalTarget,
                           elapsedMillis: 16),
            "reversalCompleted": reversedExitCompleted,
            "reducedMotionNeverReadsThePointer": calmSamples == 0 && calmReads == 0,
            "reducedMotionNeverMasks": !calmMasked,
            "reducedMotionFades": calmAlpha > 0 && calmAlpha < 1,
            "reducedMotionSettled": calmSettled && calmAlphaWhenSettled == 1,
            "scrollerInsideTheMask": scrollerInsideTheMask,
            "overlayScrollerAccepted": overlayScrollerAccepted,
            "contentMaskPresentDuringTheWave": contentMaskDuringTheWave,
            "contentMaskRemovedAfterCancel": contentMaskRemovedAfterCancel,
            "pointerSamples": samples,
        ]
        return checks
    }

    /// The scroll view of a hosted tree, if there is one.
    private static func findScrollView(in view: NSView) -> PoemScrollView? {
        if let scroll = view as? PoemScrollView { return scroll }
        for subview in view.subviews {
            if let found = findScrollView(in: subview) { return found }
        }
        return nil
    }

    /// True when `view` is `root` itself or lives in its subtree.
    private static func isDescendant(_ view: NSView, of root: NSView?) -> Bool {
        guard let root else { return false }
        var current: NSView? = view
        while let node = current {
            if node === root { return true }
            current = node.superview
        }
        return false
    }
}
