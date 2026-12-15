import Foundation
import CaesuraCore

enum MediaCommandOutcome: Equatable {
    case sent(playingAfter: Bool?)
    case refused(String)
}

protocol SystemMediaSessionSource: AnyObject {
    func readSession() -> SystemMediaSession?
    func sendPause(expected: SystemMediaSession, allowedBundleIdentifiers: Set<String>) -> MediaCommandOutcome
    func sendPlay(expected: SystemMediaSession, allowedBundleIdentifiers: Set<String>) -> MediaCommandOutcome
    func cancelPendingWork()
}

extension SystemMediaSessionSource {
    func cancelPendingWork() {}
}

/// UI calls only update a small locked state and enqueue work. Reads and media
/// commands are serialized away from the main thread. Ending a break always
/// enqueues its finish, so a pause still in flight can be compensated when it
/// returns. A new break invalidates the old finish and inherits any owned pause.
///
/// A pause is owned as soon as its command was sent. The state of a player
/// follows the command with a delay, and a browser may need longer than the
/// short confirmation of the helper: an unconfirmed pause is therefore never
/// given up. Only a fresh read decides whether an owned pause may be resumed
/// — the very same session with the very same media item, still paused.
final class SystemMediaPlaybackController {
    /// How long a break waits for the pause before it opens anyway.
    static let pauseWaitLimit: TimeInterval = 2
    /// How long a sent pause is watched for the state that confirms it.
    static let pauseConfirmationWindow: TimeInterval = 3
    /// The pause between two reads that watch a sent pause.
    static let pauseConfirmationInterval: TimeInterval = 0.25
    /// How often the end of a break reads the session again when it cannot be
    /// read, or when the helper refuses the resume.
    static let finishAttempts = 3
    /// The pause between two attempts of the end of a break.
    static let finishInterval: TimeInterval = 0.25

    private let lock = NSLock()
    private let worker = DispatchQueue(label: "caesura.system-media-playback", qos: .utility)
    private let source: SystemMediaSessionSource
    private let pauseWaitLimit: TimeInterval
    private let pauseConfirmationWindow: TimeInterval
    private var generation = 0
    private var active = false
    private var stopped = false
    private var allowed: Set<String> = []
    private var owned: SystemMediaSession?

    init(source: SystemMediaSessionSource = MediaSessionTransport.make(),
         pauseWaitLimit: TimeInterval = SystemMediaPlaybackController.pauseWaitLimit,
         pauseConfirmationWindow: TimeInterval = SystemMediaPlaybackController.pauseConfirmationWindow) {
        self.source = source
        self.pauseWaitLimit = pauseWaitLimit
        self.pauseConfirmationWindow = pauseConfirmationWindow
    }

    var didPause: Bool {
        lock.lock(); defer { lock.unlock() }
        return owned != nil
    }

    /// Starts the pause of a break.
    ///
    /// `completion` runs on the main queue exactly once: when the pause attempt
    /// is over, or when the break has waited long enough — whichever comes
    /// first. The break opens with it, so the media is paused before the first
    /// frame of its reveal; a helper that hangs can never hold a break back.
    func beginBreak(allowedBundleIdentifiers: Set<String>, completion: (() -> Void)? = nil) {
        lock.lock()
        guard !stopped else {
            lock.unlock()
            if let completion { DispatchQueue.main.async(execute: completion) }
            return
        }
        generation &+= 1
        let token = generation
        active = true
        allowed = allowedBundleIdentifiers
        lock.unlock()
        guard let completion else {
            worker.async { [weak self] in self?.pause(token: token) }
            return
        }
        let once = MainQueueOnce(completion)
        worker.async { [weak self] in
            self?.pause(token: token)
            DispatchQueue.main.async { once.fire() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + pauseWaitLimit) { once.fire() }
    }

    func endBreak() {
        lock.lock()
        guard !stopped else { lock.unlock(); return }
        generation &+= 1
        let token = generation
        active = false
        lock.unlock()
        worker.async { [weak self] in self?.finish(token: token) }
    }

    func updateAllowedApplications(_ identifiers: Set<String>) {
        lock.lock()
        guard !stopped else { lock.unlock(); return }
        allowed = identifiers
        let token = generation
        let shouldRelease = active
        lock.unlock()
        if shouldRelease {
            // This also runs after an in-flight pause, so adding that app to
            // the allowlist releases a pause whose confirmation arrived later.
            worker.async { [weak self] in self?.finish(token: token, allowedOnly: true) }
        }
    }

    func shutdown() {
        lock.lock()
        stopped = true
        active = false
        generation &+= 1
        owned = nil
        lock.unlock()
        source.cancelPendingWork()
    }

    func waitForPendingWork() { worker.sync {} }

    private func pause(token: Int) {
        guard pauseContext(token) != nil, let current = source.readSession(),
              let exemptions = pauseContext(token) else { return }
        lock.lock()
        if let previous = owned {
            let same = SystemMediaPlaybackPolicy.isSameSession(previous, current)
                && SystemMediaPlaybackPolicy.isSameMediaItem(previous, current)
            if !same || current.isPlaying { owned = nil }
        }
        lock.unlock()
        guard SystemMediaPlaybackPolicy.mayPause(current, allowedBundleIdentifiers: exemptions),
              pauseContext(token) != nil else { return }
        switch source.sendPause(expected: current, allowedBundleIdentifiers: exemptions) {
        case .refused(let reason):
            Log.info("Caesura: system media pause refused — \(reason)")
        case .sent(let playingAfter):
            // The command was delivered: the pause is owned from here on, even
            // when the state has not followed it yet. Record it even when it
            // lands late: endBreak's queued finish then restores it, or the
            // new active break inherits it. Shutdown is the sole exception and
            // never starts media on the way out.
            lock.lock()
            if !stopped { owned = current }
            lock.unlock()
            if playingAfter == false {
                Log.info("Caesura: confirmed system media pause for '\(current.bundleIdentifier)'")
            } else {
                confirmPause(current, token: token)
            }
        }
    }

    /// Watches a sent pause until the session shows it.
    ///
    /// The state of a player follows the command with a delay, and a browser
    /// may need longer than the short confirmation of the helper. The pause
    /// stays owned either way — only the fresh read of the end of the break
    /// decides whether it may be resumed.
    private func confirmPause(_ paused: SystemMediaSession, token: Int) {
        let deadline = Date().addingTimeInterval(pauseConfirmationWindow)
        while Date() < deadline {
            // The break ended in the meantime: its queued finish reads the
            // session itself.
            guard pauseContext(token) != nil else { return }
            Thread.sleep(forTimeInterval: Self.pauseConfirmationInterval)
            guard let current = source.readSession() else { return }
            guard SystemMediaPlaybackPolicy.isSameSession(paused, current),
                  SystemMediaPlaybackPolicy.isSameMediaItem(paused, current) else { return }
            if !current.isPlaying {
                Log.info("Caesura: confirmed system media pause for "
                         + "'\(paused.bundleIdentifier)' (the state followed later)")
                return
            }
        }
        Log.warn("Caesura: system media pause was sent but not confirmed for "
                 + "'\(paused.bundleIdentifier)'")
    }

    private func finish(token: Int, allowedOnly: Bool = false) {
        guard let remembered = finishContext(token, allowedOnly: allowedOnly) else { return }
        // True once a Play went out: the session that plays again is then the
        // proof that the resume arrived, not a reason to skip it.
        var sentPlay = false
        for attempt in 1...Self.finishAttempts {
            guard finishContext(token, allowedOnly: allowedOnly) == remembered else { return }
            let current = source.readSession()
            guard finishContext(token, allowedOnly: allowedOnly) == remembered else { return }
            guard SystemMediaPlaybackPolicy.mayResume(remembered: remembered, current: current) else {
                if sentPlay, let current, current.isPlaying,
                   SystemMediaPlaybackPolicy.isSameSession(remembered, current),
                   SystemMediaPlaybackPolicy.isSameMediaItem(remembered, current) {
                    release(remembered, token: token)
                    Log.info("Caesura: confirmed system media resume (the state followed later)")
                    return
                }
                // A session that cannot be read may be back in a moment (a
                // helper that failed once, a browser that re-registers its
                // session); a session that plays again or that is another one
                // is the answer itself.
                guard current == nil, attempt < Self.finishAttempts else {
                    release(remembered, token: token)
                    Log.info("Caesura: \(skipReason(remembered: remembered, current: current)); "
                             + "resume skipped")
                    return
                }
                Thread.sleep(forTimeInterval: Self.finishInterval)
                continue
            }
            // A pause we already own may be released after its app was added to
            // the allowlist. Target/item guards still apply to the explicit Play.
            let outcome = source.sendPlay(expected: remembered, allowedBundleIdentifiers: [])
            switch outcome {
            case .sent(let playingAfter):
                if playingAfter == true {
                    release(remembered, token: token)
                    Log.info("Caesura: confirmed system media resume")
                    return
                }
                // The state has not followed the command yet, or the command
                // was ignored: read the session again. The next attempt sends
                // the Play again while the very same session is still paused.
                sentPlay = true
                guard attempt < Self.finishAttempts else {
                    release(remembered, token: token)
                    Log.warn("Caesura: system media resume was not confirmed")
                    return
                }
                Thread.sleep(forTimeInterval: Self.finishInterval)
            case .refused(let reason):
                guard attempt < Self.finishAttempts else {
                    release(remembered, token: token)
                    Log.info("Caesura: system media resume refused — \(reason)")
                    return
                }
                // The helper saw something else than the read right before it:
                // read the session again instead of giving the pause up.
                Thread.sleep(forTimeInterval: Self.finishInterval)
            }
        }
    }

    /// Why an owned pause may not be resumed.
    private func skipReason(remembered: SystemMediaSession, current: SystemMediaSession?) -> String {
        guard let current else { return "system media session could not be read" }
        if current.isPlaying { return "system media plays again" }
        if !SystemMediaPlaybackPolicy.isSameSession(remembered, current) {
            return "another application reports system media"
        }
        return "another media item plays"
    }

    private func pauseContext(_ token: Int) -> Set<String>? {
        lock.lock(); defer { lock.unlock() }
        return !stopped && active && generation == token ? allowed : nil
    }

    private func finishContext(_ token: Int, allowedOnly: Bool) -> SystemMediaSession? {
        lock.lock(); defer { lock.unlock() }
        guard !stopped, generation == token, let session = owned else { return nil }
        if allowedOnly {
            guard active, SystemMediaPlaybackPolicy.keepsPlaying(session,
                allowedBundleIdentifiers: allowed) else { return nil }
        } else if active { return nil }
        return session
    }

    private func release(_ session: SystemMediaSession, token: Int) {
        lock.lock(); defer { lock.unlock() }
        if generation == token && owned == session { owned = nil }
    }
}

/// Runs a block on the main queue exactly once, whichever caller comes first.
private final class MainQueueOnce {
    private var block: (() -> Void)?

    init(_ block: @escaping () -> Void) { self.block = block }

    /// Only ever called from a block of the main queue.
    func fire() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard let block else { return }
        self.block = nil
        block()
    }
}
