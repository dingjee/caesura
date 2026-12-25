import AppKit
import SwiftUI
import CaesuraCore

/// Native break window: borderless, transparent, non-activating, always-on-top overlay
/// sized relative to its screen (legacy BrowserWindow flags). `showBreaksAsRegularWindows`
/// gives a framed, activatable window instead. One window per screen; non-content
/// screens get blank overlays (legacy `?blank=1`).
final class BreakWindow: NSWindow {
    /// The content of the window: the blurred background is its bottom layer, the
    /// break content is the top one.
    ///
    /// The layers are siblings on purpose. An effect view that is a child of the
    /// break content is drawn *over* it (AppKit draws the subviews of a view above
    /// the view itself), which hides the idea, the countdown and the buttons, and a
    /// nested effect view does not sample the desktop behind the window.
    private let contentContainer = NSView()
    /// The host of the break content that carries the content mask.
    ///
    /// The host is NOT flipped: the content of a break is a SwiftUI hosting
    /// view, and a flipped view would read the alpha raster upside down. The
    /// host gives the content one coordinate system of its own — the plain,
    /// non-flipped one of the window — so the raster of the reveal means the
    /// same thing for the content and for the blurred material below it.
    private let revealMaskHost = NSView()
    private var visualEffectView: NSVisualEffectView?
    private var breakContentView: NSView?
    /// The reused alpha mask of the radial reveal on the content host
    /// (the effect view has its own documented `maskImage`). Only its
    /// contents change while the wave runs; it is removed when settled.
    private var revealMaskLayer: CALayer?

    convenience init(screen: NSScreen, contentRect: NSRect, regularWindows: Bool, fullscreen: Bool) {
        self.init(contentRect: contentRect,
                  styleMask: regularWindows ? [.titled, .closable] : [.borderless],
                  backing: .buffered, defer: false)
        if !regularWindows {
            isOpaque = false
            backgroundColor = .clear
            level = .popUpMenu
            isMovable = false
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            standardWindowButton(.closeButton)?.isHidden = true
        } else {
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        contentContainer.frame = NSRect(origin: .zero, size: contentRect.size)
        contentContainer.autoresizingMask = [.width, .height]
        contentContainer.wantsLayer = true
        // The host of the break content: not flipped, so the alpha raster of
        // the reveal reads the same way in the content and in the material.
        revealMaskHost.frame = contentContainer.bounds
        revealMaskHost.autoresizingMask = [.width, .height]
        revealMaskHost.wantsLayer = true
        contentContainer.addSubview(revealMaskHost)
        contentView = contentContainer
        self.setFrame(contentRect, display: true)
        hasShadow = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = false
    }

    override var canBecomeKey: Bool { styleMask.contains(.titled) }
    override var canBecomeMain: Bool { styleMask.contains(.titled) }

    /// The break content of the window, drawn above the blurred background.
    func setBreakContent(_ view: NSView) {
        breakContentView = view
        view.frame = revealMaskHost.bounds
        view.autoresizingMask = [.width, .height]
        revealMaskHost.addSubview(view)
        // The first layout happens before the window is ordered front, so that the
        // window never shows an empty frame.
        contentContainer.layoutSubtreeIfNeeded()
    }

    /// Legacy `vibrancy: 'hud'` + `visualEffectState: 'active'` on macOS.
    ///
    /// The effect view is a direct child of the window's content view and sits below
    /// the break content, so that the blurred desktop shows behind the break and the
    /// text and the buttons stay readable on top of it.
    func setBlurredBackground(_ enabled: Bool) {
        guard enabled else {
            visualEffectView?.removeFromSuperview()
            visualEffectView = nil
            return
        }
        guard visualEffectView == nil else { return }
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.autoresizingMask = [.width, .height]
        effect.frame = contentContainer.bounds
        // The material sits below the host of the break content — the two are
        // siblings, so the content is never drawn under the material.
        contentContainer.addSubview(effect, positioned: .below, relativeTo: revealMaskHost)
        visualEffectView = effect
        Log.info("Caesura: blurred background enabled for the break window")
    }

    /// The container the origin is converted into: everything the window
    /// shows — the blurred material below and the break content above.
    var revealContainer: NSView {
        contentContainer
    }

    /// The view that actually carries the content mask: the host of the break
    /// content only, so the material is masked solely through its own
    /// documented `maskImage` and the two masks can never double-feather.
    ///
    /// The host is not flipped and shares the frame of the material, so one
    /// origin — read in the non-flipped space of the window — describes the
    /// same point for the backdrop and for the content.
    var revealMaskTarget: NSView? {
        revealMaskHost
    }

    /// The bounds the mask raster is built for (the host of the break content).
    var revealMaskBounds: CGRect {
        revealMaskHost.bounds
    }

    /// Applies (or, with nil, removes) the radial reveal masks for one frame.
    ///
    /// The material is masked through the documented `maskImage`, the only
    /// mask that also reaches the desktop sampled behind the window; a layer
    /// mask alone would leave that backdrop in place. The break content
    /// carries the identical alpha mask on the layer of its own host, so the
    /// blurred backdrop and the content reveal together, pixel for pixel.
    ///
    /// The layer mask sits on the host of the content and on nothing else:
    /// masking the whole container would feather the material a second time.
    ///
    /// Implicit layer actions are disabled: the contents and the frame change
    /// every frame and must never pick up a default fade animation.
    func applyRevealMask(maskImage: NSImage?, contentImage: CGImage?) {
        CATransaction.begin()
        CATransaction.setValue(true, forKey: kCATransactionDisableActions)
        visualEffectView?.maskImage = maskImage
        if let contentImage, let host = revealMaskTarget, let layer = host.layer {
            let maskLayer = revealMaskLayer ?? makeRevealMaskLayer()
            maskLayer.frame = host.bounds
            maskLayer.contents = contentImage
            maskLayer.contentsGravity = .resize
            layer.mask = maskLayer
        } else {
            revealMaskLayer = nil
            revealMaskTarget?.layer?.mask = nil
        }
        CATransaction.commit()
    }

    /// The mask layer of the content: its own actions are disabled as well,
    /// so a change of the contents can never be animated by Core Animation.
    private func makeRevealMaskLayer() -> CALayer {
        let maskLayer = CALayer()
        maskLayer.actions = ["contents": NSNull(), "frame": NSNull(),
                             "bounds": NSNull(), "position": NSNull()]
        revealMaskLayer = maskLayer
        return maskLayer
    }
}

/// Creates and tears down the windows of one running break; owns the per-break
/// shortcut and manual-await transitions (legacy startMicrobreak/startBreak).
final class BreakSession: NSObject, NSWindowDelegate {
    /// Why a break ended.
    ///
    /// The reasons are kept apart because they mean different things: only a
    /// break that really reached its captured duration may count the poem of
    /// the break as shown. A skipped, postponed or cancelled break ends the
    /// break without counting a showing.
    enum Outcome {
        /// The break is still running.
        case running
        /// The break reached its captured duration.
        case elapsed
        /// The break was ended early by the user (skip, close, shortcut).
        case skipped
        /// The break was postponed.
        case postponed
        /// The break was cancelled (pause, reset, quit).
        case cancelled
    }

    let mini: Bool
    /// The content of the break. The timeline of the break (`started`) is
    /// rebased when the windows open: a break may wait for its media pause
    /// before it shows, and it lasts its full duration from its first frame.
    private(set) var model: BreakContentView.Model
    /// True when the break may count a showing of the poem. A replay of the
    /// last break shows the same poem again and must not count it twice.
    let countsPoemShowing: Bool
    /// True once the showing of this break was counted.
    private var didCountPoemShowing = false
    /// Why the break ended (`.running` while it runs).
    private(set) var outcome: Outcome = .running
    /// True once the windows of the break are on the screen. A break that is
    /// still waiting for its media pause is running but not presented.
    private(set) var isPresented = false
    private(set) var windows: [BreakWindow] = []
    private(set) var states: [BreakWindowState] = []
    /// The states of the windows that show the break content (one per display).
    private(set) var contentStates: [BreakWindowState] = []
    /// The state that drives the break: the first window with content (legacy starts
    /// the break on the first display).
    private(set) var contentState: BreakWindowState?
    /// True while the break waits for a manual finish.
    private(set) var isManualAwait = false
    var powerFullscreen = false
    var revealSettled: Bool { revealDriver?.isSettled == true }
    /// The reveal of this break: one wave over all the windows of the break.
    /// It is created with the pointer position of the moment and it outlives
    /// the session when the break ends (the visual tail).
    private var revealDriver: BreakRevealDriver?
    var onPostpone: (() -> Void)?
    var onSkip: (() -> Void)?
    var onFinish: (() -> Void)? // manual finish / automatic completion
    var onCountdownEnd: (() -> Void)?
    /// Returning `false` prevents the window from closing (legacy strict-mode guard).
    var onCloseRequested: ((BreakSession) -> Bool)?
    /// Development-only probe (lifecycle test): invoked with the window index right
    /// before each window is ordered out in close() and relayout().
    var onWindowDiscarded: ((Int, NSWindow) -> Void)?

    init(mini: Bool, model: BreakContentView.Model, countsPoemShowing: Bool = false) {
        self.mini = mini
        self.model = model
        self.countsPoemShowing = countsPoemShowing
    }

    /// Counts the poem of this break as shown. Only a break that reached its
    /// captured duration is allowed to, and only once — a manual finish that
    /// follows the countdown end must not count a second time.
    ///
    /// Returns true when this call counted the showing.
    @discardableResult
    func commitPoemShowing() -> Bool {
        guard !didCountPoemShowing else { return false }
        guard countsPoemShowing else { return false }
        guard outcome == .running || outcome == .elapsed else { return false }
        didCountPoemShowing = true
        return true
    }

    /// Records why the break ended.
    func end(outcome: Outcome) {
        self.outcome = outcome
        // A cancelled break ends at once: the tail of the last break is
        // discarded instead of running on.
        if outcome == .cancelled {
            BreakRevealDriver.discardPendingTail()
        }
    }

    /// `screens` are the displays the break is shown on; `contentScreen` is the display
    /// that carries the break content. `contentScreen == nil` means every screen shows
    /// the content (legacy `breakContentScreen: all`).
    ///
    /// `started` is the instant the timeline of the break begins: the windows
    /// open now, so the countdown, the poem and the deadline of the break all
    /// count from the first frame — not from the moment the break was prepared.
    func show(screens: [NSScreen], contentScreen: NSScreen?, settings: SettingsStore,
              started: Int64? = nil) {
        if let started {
            model.started = started
            model.poem = model.poem?.rebased(startedAt: started)
        }
        states = []
        // A new break discards the tail of the last one: a stale tail must
        // never touch the windows of this break.
        BreakRevealDriver.discardPendingTail()
        presentWindows(screens: screens, contentScreen: contentScreen, settings: settings)
        isPresented = true
    }

    /// Re-creates the windows after a display layout change (hot-plug). The break
    /// deadline, the countdown and the manual-await phase are preserved: only the
    /// windows are replaced.
    func relayout(screens: [NSScreen], contentScreen: NSScreen?, settings: SettingsStore) {
        // A break that still waits for its media pause is not on the screen
        // yet: it opens with the layout of the moment it shows.
        guard isPresented else { return }
        // The wave of the old windows is discarded at once: a rebuilt window
        // must never be touched by a stale completion.
        revealDriver?.cancel()
        revealDriver = nil
        BreakRevealDriver.discardPendingTail()
        // relayout and close overwrite the probes with the windows they discard, so
        // the lifecycle test asserts a release between the steps.
        for (index, window) in windows.enumerated() {
            onWindowDiscarded?(index, window)
            window.delegate = nil
            window.orderOut(nil)
        }
        windows.removeAll()
        // The trimmed states take their countdown timers with them: a repeating
        // timer stays scheduled in the run loop until it is invalidated.
        while states.count > screens.count { states.removeLast().stop() }
        while states.count < screens.count { states.append(BreakWindowState()) }
        presentWindows(screens: screens, contentScreen: contentScreen, settings: settings)
        // The manual-await phase survives a display change.
        if isManualAwait {
            contentStates.forEach { $0.enterManualAwait() }
        }
    }

    private func presentWindows(screens: [NSScreen], contentScreen: NSScreen?, settings: SettingsStore) {
        let regularWindows = settings.getBool("showBreaksAsRegularWindows")
        let allScreens = settings.getBool("allScreens")
        let widthPercent = CGFloat(settings.getDouble("breakWindowWidth"))
        let heightPercent = CGFloat(settings.getDouble("breakWindowHeight"))
        let fullscreen = powerFullscreen || settings.getBool("fullscreen")
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // Less transparency: the break keeps an opaque, readable background and
        // the material behind it is not used at all.
        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency

        // Legacy blanks the other screens only when the break is an overlay
        // (not a regular window) and a single content screen was selected.
        let useContentScreen = contentScreen != nil && allScreens && !regularWindows

        contentStates.removeAll()
        contentState = nil

        // Every frame is known before the first window is shown: the wave has
        // to reach the last corner of the last display.
        let frames = screens.map {
            BreakSession.bounds(for: $0, widthPercent: widthPercent,
                                heightPercent: heightPercent, fullscreen: fullscreen)
        }
        // The pointer is read once: the wave has one origin for every display.
        let pointer = NSEvent.mouseLocation
        // The pace of the wave is the preference of the reader; Reduced Motion
        // keeps its short fade whatever the preference says (the driver).
        let entryMillis = BreakRevealTiming.millis(settings: settings)
        let driver = BreakRevealDriver(
            origin: GlobalPoint(x: pointer.x, y: pointer.y),
            targetFrames: frames.map {
                GlobalRect(x: $0.origin.x, y: $0.origin.y,
                           width: $0.size.width, height: $0.size.height)
            },
            reduceMotion: reduceMotion,
            regularWindows: regularWindows,
            entryMillis: entryMillis,
            exitMillis: BreakRevealTiming.exitMillis(forEntryMillis: entryMillis))
        revealDriver = driver

        for (index, screen) in screens.enumerated() {
            let isBlank = useContentScreen && screen !== contentScreen
            let window = BreakWindow(screen: screen, contentRect: frames[index],
                                     regularWindows: regularWindows, fullscreen: fullscreen)
            window.delegate = self
            let state: BreakWindowState
            if index < states.count {
                state = states[index]
            } else {
                state = BreakWindowState()
                states.append(state)
            }
            var windowModel = model
            windowModel.blank = isBlank
            if reduceTransparency {
                // Less transparency: the background of the break stays opaque,
                // so the text of the poem stays readable on it.
                windowModel.backgroundColor =
                    Color(hex: Utils.backgroundColor(color: model.themeColor,
                                                     transparentMode: false, opacity: 1))
                    ?? windowModel.backgroundColor
            }
            let view = BreakContentView(state: state,
                                        model: windowModel,
                                        onPostpone: { [weak self] in self?.onPostpone?() },
                                        onFinish: { [weak self] in self?.handleFinishButton() })
            if !isBlank {
                // Only the first window with content drives the break (legacy emits
                // the break event on one display only); the others mirror it.
                contentStates.append(state)
                if contentState == nil {
                    contentState = state
                    state.onCountdownEnd = { [weak self] in self?.onCountdownEnd?() }
                }
            }
            let hosting = NSHostingView(rootView: view)
            window.setBreakContent(hosting)
            window.setBlurredBackground(settings.getBool("blurredBackground") && !reduceTransparency)
            // The hidden mask of the wave is applied before the window is
            // ordered front: the first frame is never an unmasked one.
            driver.attach(window: window, index: index)
            window.orderFrontRegardless()
            windows.append(window)
            if !isBlank {
                state.start(model: windowModel)
            }
            Log.info("Caesura: showing window \(index + 1) of \(screens.count)\(isBlank ? " (blank)" : "")")
        }
        // One wave for all the windows: it starts when the last one is in.
        driver.startEntry()
    }

    static func bounds(for screen: NSScreen, widthPercent: CGFloat, heightPercent: CGFloat,
                       fullscreen: Bool) -> NSRect {
        let screenBounds = screen.frame
        if fullscreen {
            // Cover the screen (legacy macOS used kiosk; covers the same area).
            return screenBounds
        }
        let width = floor(screenBounds.width * widthPercent)
        let height = floor(screenBounds.height * heightPercent)
        return NSRect(x: screenBounds.midX - width / 2,
                      y: screenBounds.midY - height / 2,
                      width: width, height: height)
    }

    /// Legacy prevents closing the break window while the countdown runs in strict mode.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let onCloseRequested else { return true }
        return onCloseRequested(self)
    }

    private func handleFinishButton() {
        if contentState?.manualAwait ?? false {
            onFinish?()
        } else {
            onSkip?()
        }
    }

    /// Legacy `enter-manual-await`: keep windows, show elapsed time and a Finish button.
    /// The transition happens once and reaches every window with content.
    func enterManualAwait() {
        guard !isManualAwait else { return }
        isManualAwait = true
        contentStates.forEach { $0.enterManualAwait() }
        Log.info("Caesura: entering manual finish phase (\(mini ? "Mini" : "Long") break)")
    }

    /// Ends the break: the countdown and every callback stop right now. Only
    /// the visual tail of the reveal may remain — the driver keeps the old
    /// windows alive until its last frame and orders them out there.
    ///
    /// `completion` runs exactly once, when the windows are really gone: after
    /// the last frame of the tail, or right away when no tail runs (a
    /// cancelled break, a break that was never presented). The media that was
    /// paused for the break plays again with it. A tail that a newer break
    /// discards never completes: that break owns the media by then.
    func close(completion: (() -> Void)? = nil) {
        states.forEach { $0.stop() }
        states.removeAll()
        contentStates.removeAll()
        contentState = nil
        isManualAwait = false
        // The callbacks of the session end with the session: a late timer or
        // a late click must not reach the coordinator any more.
        onPostpone = nil
        onSkip = nil
        onFinish = nil
        onCountdownEnd = nil
        onCloseRequested = nil

        let oldWindows = windows
        windows.removeAll()
        // The windows do not talk to the session any more.
        for window in oldWindows { window.delegate = nil }

        let driver = revealDriver
        revealDriver = nil
        let discarded = onWindowDiscarded
        onWindowDiscarded = nil

        var reported = false
        let report = {
            guard !reported else { return }
            reported = true
            completion?()
        }

        var tailStarted = false
        if let driver, outcome != .cancelled {
            // The tail reports the discarded windows itself, right before it
            // orders them out.
            driver.onWindowDiscarded = discarded
            tailStarted = driver.beginDismissal { [oldWindows] in
                // The tail kept the old windows alive until this frame.
                _ = oldWindows
                report()
            }
        } else {
            // A cancelled break ends at once: the wave is discarded and the
            // windows go without a tail.
            driver?.cancel()
        }
        if tailStarted { return }
        // No tail: the windows are ordered out right away.
        for (index, window) in oldWindows.enumerated() {
            discarded?(index, window)
            window.orderOut(nil)
        }
        report()
    }

    var hasVisibleWindow: Bool {
        windows.contains { $0.isVisible }
    }
}
