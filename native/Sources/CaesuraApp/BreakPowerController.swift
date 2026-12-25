import AppKit
import IOKit.ps
import IOKit.pwr_mgt
import CaesuraCore

/// Lives only for a presented, opted-in break. No global event taps or
/// changes to the user's energy or authentication settings.
final class BreakPowerController {
    private weak var session: BreakSession?
    private let settings: SettingsStore
    private let assertion: DisplaySleepAssertion
    private var policy: BreakPowerPolicy
    private var timer: Timer?
    private var pointer = NSEvent.mouseLocation
    private var active: Bool
    private var nextCheck: Int64 = 0
    private var attempted = false
    private var wakeInput = false
    private var idleAssertion: IOPMAssertionID = 0
    private(set) var ownsSleep = false
    private var confirmed = false

    static func eligible(settings: SettingsStore) -> Bool {
        let enabled = settings.getBool("autoLowPowerBreaks")
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        guard enabled, lowPower, !settings.getBool("showBreaksAsRegularWindows"),
              let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return BreakPowerPolicy.eligible(enabled: enabled, onBattery: source as String == kIOPMBatteryPowerKey,
                                         lowPower: lowPower)
    }

    init(session: BreakSession, assertion: DisplaySleepAssertion, settings: SettingsStore) {
        self.session = session
        self.assertion = assertion
        self.settings = settings
        active = session.powerFullscreen
        let model = session.model
        let timeline = session.contentState?.poemTimeline ??
            PoemTimeline.scaled(mini: model.mini, toDuration: model.duration)
        policy = BreakPowerPolicy(mini: model.mini, duration: model.duration, timeline: timeline)
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard let session else { stop(); return }
        let elapsed = SystemClock().nowMillis - session.model.started
        if elapsed >= nextCheck {
            nextCheck = elapsed + 1000
            let wasActive = active
            active = Self.eligible(settings: settings)
            if active && !session.powerFullscreen && elapsed < session.model.duration {
                // The user unplugged during an ordinary, possibly inset break.
                // Keep the captured deadline and poem position across relayout.
                session.powerFullscreen = true
                let screens = ScreenManager(settings: settings)
                session.relayout(screens: screens.targetScreens(),
                                 contentScreen: screens.contentDisplayScreen(), settings: settings)
                guard timer != nil else { return }
            }
            if !active && !wasActive {
                timer?.fireDate = Date(timeIntervalSinceNow: 1)
                return
            }
            if !active && ownsSleep { releaseSleep(wake: true) }
        }
        // Start warming the panel just before the closing wave. Keep its
        // first frame black even if the display takes time to respond.
        if ownsSleep && session.model.duration - elapsed <= 700 { releaseSleep(wake: true) }
        if ownsSleep || !active {
            timer?.fireDate = Date(timeIntervalSinceNow: 0.5)
            if ownsSleep { return }
        }
        let location = NSEvent.mouseLocation
        let input = wakeInput || pointer != location || IdleMonitor.systemIdleMillis() < min(150, elapsed)
        pointer = location
        wakeInput = false
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let frame = policy.frame(elapsed: elapsed, active: active, input: input,
                                 hovering: session.contentStates.contains { $0.isReadingPoem },
                                 reduceMotion: reduced)
        for state in session.states {
            state.applyPowerFrame(black: frame.black, hide: frame.hideContent, reduced: reduced)
        }
        guard frame.sleep, !attempted, session.revealSettled, !AppPaths.isIsolatedRun,
              session.powerFullscreen,
              !NSScreen.screens.isEmpty, NSScreen.screens.allSatisfy({ screen in
                  session.windows.contains { $0.screen === screen }
              }),
              session.windows.allSatisfy({ $0.isVisible && $0.styleMask == .borderless && $0.frame == $0.screen?.frame }),
              Self.eligible(settings: settings) else { return }
        requestSleep()
    }

    private func requestSleep() {
        attempted = true
        guard IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                          IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                          "Caesura timed break" as CFString, &idleAssertion) == kIOReturnSuccess
        else { return }
        ownsSleep = true
        assertion.end()
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        task.arguments = ["displaysleepnow"]
        task.standardError = FileHandle.nullDevice
        task.terminationHandler = { [weak self] process in
            guard process.terminationStatus != 0 else { return }
            DispatchQueue.main.async { [weak self] in
                self?.releaseSleep(wake: false)
                Log.warn("Caesura: display sleep request failed")
            }
        }
        do { try task.run() } catch {
            releaseSleep(wake: false)
            Log.warn("Caesura: display sleep unavailable")
            return
        }
        // A refused request must not swallow a later, unrelated display sleep.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.ownsSleep, !self.confirmed else { return }
            self.releaseSleep(wake: false)
        }
    }

    func didSleep() { confirmed = true }

    func didWake() {
        releaseSleep(wake: false)
        timer?.fireDate = Date(timeIntervalSinceNow: 0.1)
        wakeInput = true
        tick()
    }

    private func releaseSleep(wake: Bool) {
        guard ownsSleep else { return }
        ownsSleep = false
        assertion.begin()
        IOPMAssertionRelease(idleAssertion)
        if wake {
            var id: IOPMAssertionID = 0
            IOPMAssertionDeclareUserActivity("Caesura break" as CFString, kIOPMUserActiveLocal, &id)
        }
    }

    func stop(wake: Bool = true) {
        timer?.invalidate()
        timer = nil
        releaseSleep(wake: wake)
    }
}
