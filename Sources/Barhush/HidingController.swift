import Foundation
import Observation

/// Owns the one piece of state that matters: are the icons hidden or not.
@Observable
final class HidingController {
    private(set) var isHidden = false
    /// Why hiding isn't working, in words for Settings. nil when all is well.
    private(set) var problem: String?

    @ObservationIgnored var onChange: (() -> Void)?
    /// True while hiding would interrupt the user (pointer in the bar, a menu open).
    @ObservationIgnored var isBusy: () -> Bool = { false }
    /// Runs when the icons appear, so `isBusy` can note what was already on screen.
    @ObservationIgnored var willShow: (() -> Void)?

    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let engine: RestrictionEngine
    @ObservationIgnored private let ownBundleID: String
    @ObservationIgnored private let isInApplications: Bool
    @ObservationIgnored private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void

    @ObservationIgnored private var handle: Any?
    /// Bumped on every request, so an answer that arrives late is discarded.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var cancelTimer: (() -> Void)?

    static let busyRetry: TimeInterval = 1.5

    init(preferences: Preferences,
         engine: RestrictionEngine = SystemRestrictionEngine(),
         ownBundleID: String = Bundle.main.bundleIdentifier ?? "app.barhush.mac",
         isInApplications: Bool = Bundle.main.bundlePath.hasPrefix("/Applications/"),
         schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void = HidingController.runLoopTimer) {
        self.preferences = preferences
        self.engine = engine
        self.ownBundleID = ownBundleID
        self.isInApplications = isInApplications
        self.schedule = schedule
    }

    func toggle() { isHidden ? show() : hide() }

    func hide() {
        stopTimer()
        // Elsewhere macOS may not recognise us, and would hide our own chevron too.
        guard isInApplications else {
            return fail("Move Barhush to your Applications folder, then open it again.")
        }
        guard engine.isAvailable else {
            return fail("This version of macOS doesn't support hiding yet. Your icons stay visible.")
        }
        isHidden = true
        apply()
        onChange?()
    }

    func show() {
        generation += 1
        willShow?()
        release()
        isHidden = false
        onChange?()
        startTimer()
    }

    /// Kept icons changed, or the Mac woke up: send macOS the current list again.
    func refresh() {
        if isHidden { apply() }
    }

    func hideDelayChanged() {
        if !isHidden { startTimer() }
    }

    func shutDown() {
        generation += 1
        stopTimer()
        release()
        isHidden = false
    }

    // MARK: - Private

    private func apply() {
        generation += 1
        let request = generation
        let list = AllowList(own: ownBundleID, keptApps: preferences.keptApps,
                             hiddenSystemItems: preferences.hiddenSystemItems)
        engine.activate(list) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let new):
                guard request == self.generation else { return self.engine.invalidate(new) }
                // Drop the old one only now, so hidden icons never flash.
                self.release()
                self.handle = new
                self.problem = nil
            case .failure(let error):
                guard request == self.generation else { return }
                NSLog("Barhush: hiding failed: %@", error.localizedDescription)
                // Keep working with the previous list if there is one.
                self.fail("macOS didn't hide the icons. Click the chevron to try again.",
                          staysHidden: self.handle != nil)
            }
        }
    }

    private func release() {
        if let handle { engine.invalidate(handle) }
        handle = nil
    }

    private func fail(_ message: String, staysHidden: Bool = false) {
        problem = message
        isHidden = staysHidden
        onChange?()
    }

    private func startTimer() {
        stopTimer()
        guard preferences.hideDelay > 0 else { return }
        wait(TimeInterval(preferences.hideDelay))
    }

    private func wait(_ seconds: TimeInterval) {
        cancelTimer = schedule(seconds) { [weak self] in
            guard let self, !self.isHidden else { return }
            self.isBusy() ? self.wait(Self.busyRetry) : self.hide()
        }
    }

    private func stopTimer() {
        cancelTimer?()
        cancelTimer = nil
    }

    static func runLoopTimer(_ seconds: TimeInterval, _ block: @escaping () -> Void) -> () -> Void {
        let timer = Timer(timeInterval: seconds, repeats: false) { _ in block() }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        return { timer.invalidate() }
    }
}
