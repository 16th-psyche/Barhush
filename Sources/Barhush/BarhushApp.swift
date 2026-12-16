import AppKit
import Observation

@main
enum BarhushApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences()
    private lazy var controller = HidingController(preferences: preferences)
    private let activity = MenuBarActivity()
    private let clock = ClockClickWatcher()
    private var chevron: ChevronItem!
    private lazy var updater = Updater(preferences: preferences)
    private lazy var settings = SettingsWindow(preferences: preferences, controller: controller, updater: updater)

    func applicationDidFinishLaunching(_ notification: Notification) {
        chevron = ChevronItem()
        chevron.onClick = { [controller] in controller.toggle() }
        chevron.onOpenSettings = { [weak self] in self?.settings.show() }
        chevron.onCheckForUpdates = { [weak self] in
            guard let self else { return }
            settings.show()
            Task { await self.updater.check() }
        }
        updater.canRestart = { [weak self] in
            guard let self else { return false }
            return controller.isHidden && !settings.isOpen && !activity.isBusy
        }
        updater.start()
        clock.onClick = { [controller] in controller.show() }
        controller.isBusy = { [activity] in activity.isBusy }
        controller.willShow = { [activity] in activity.noteExistingWindows() }
        controller.onChange = { [weak self] in self?.stateChanged() }
        stateChanged()
        observePreferences()

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(wokeUp), name: name, object: nil)
        }

        // Let macOS place the chevron before everything around it goes.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [self] in
            controller.hide()
            if !preferences.hasLaunchedBefore {
                preferences.hasLaunchedBefore = true
                settings.show()
            }
        }
    }

    /// Opening Barhush again from Finder or Spotlight shows Settings. It also brings the
    /// icons back, so there is always a way out should macOS ever hide the chevron itself.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller.show()
        settings.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { controller.shutDown() }

    @objc private func wokeUp() { controller.refresh() }

    private func stateChanged() {
        let justShown = !controller.isHidden && clock.isActive
        chevron.update(hidden: controller.isHidden, style: preferences.chevronStyle)
        // Not from inside the chevron's own click.
        if justShown { DispatchQueue.main.async { [chevron] in chevron?.placeAtLeftEnd() } }
        clock.isActive = controller.isHidden
    }

    private func observePreferences() {
        let before = (preferences.keptApps, preferences.hiddenSystemItems, preferences.hideDelay)
        withObservationTracking {
            _ = (preferences.keptApps, preferences.hiddenSystemItems, preferences.hideDelay, preferences.chevronStyle)
        } onChange: {
            Task { @MainActor [weak self] in
                guard let self else { return }
                if before.0 != self.preferences.keptApps || before.1 != self.preferences.hiddenSystemItems {
                    self.controller.refresh()
                }
                if before.2 != self.preferences.hideDelay { self.controller.hideDelayChanged() }
                self.stateChanged()
                self.observePreferences()
            }
        }
    }
}
