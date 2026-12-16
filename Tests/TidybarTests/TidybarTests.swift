import AppKit
import Testing
@testable import Tidybar

/// Stands in for macOS: records lists and answers only when told to.
final class FakeEngine: RestrictionEngine {
    var isAvailable = true
    var lists: [AllowList] = []
    var live: Set<Int> = []
    private var waiting: [(Int, (Result<Any, Error>) -> Void)] = []

    func activate(_ list: AllowList, completion: @escaping (Result<Any, Error>) -> Void) {
        lists.append(list)
        waiting.append((lists.count, completion))
    }
    func invalidate(_ handle: Any) { live.remove(handle as! Int) }
    func answer(fail: Bool = false) {
        let pending = waiting; waiting = []
        for (id, completion) in pending {
            if fail { completion(.failure(CocoaError(.featureUnsupported))) } else { live.insert(id); completion(.success(id)) }
        }
    }
}

final class FakeClock {
    var pending: (seconds: TimeInterval, run: () -> Void)?
    func schedule(_ seconds: TimeInterval, _ run: @escaping () -> Void) -> () -> Void {
        pending = (seconds, run)
        return { self.pending = nil }
    }
    func fire() { let run = pending?.run; pending = nil; run?() }
}

struct HidingTests {
    let preferences: Preferences
    let engine = FakeEngine()
    let clock = FakeClock()
    let controller: HidingController

    init() {
        preferences = Preferences(defaults: UserDefaults(suiteName: "TidybarTests-\(UUID())")!)
        controller = HidingController(preferences: preferences, engine: engine, ownBundleID: "me",
                                      isInApplications: true, schedule: clock.schedule)
    }

    @Test func hidesEverythingExceptTidybarAndKeptItems() {
        preferences.keptApps = ["b", "a"]
        preferences.hiddenSystemItems = [6, 2]  // Wi-Fi, and the clock, which must stay
        controller.hide()
        #expect(engine.lists.last?.bundles == ["me", "a", "b"])
        #expect(engine.lists.last?.systemItems.contains(6) == false)
        #expect(engine.lists.last?.systemItems.contains(2) == true)
    }

    @Test func showReleasesAndHidesAgainAfterTenSeconds() {
        controller.hide(); engine.answer()
        #expect(engine.live.count == 1)
        controller.show()
        #expect(engine.live.isEmpty && !controller.isHidden)
        #expect(clock.pending?.seconds == 10)
        clock.fire(); engine.answer()
        #expect(controller.isHidden && engine.live.count == 1)
    }

    @Test func waitsWhileTheUserIsBusy() {
        var busy = true
        controller.isBusy = { busy }
        controller.show()
        clock.fire()
        #expect(!controller.isHidden && clock.pending?.seconds == HidingController.busyRetry)
        busy = false
        clock.fire()
        #expect(controller.isHidden)
    }

    @Test func neverHidesByItselfWhenTurnedOff() {
        preferences.hideDelay = 0
        controller.show()
        #expect(clock.pending == nil)
    }

    @Test func lateAnswerAfterShowDoesNotHide() {
        controller.hide()
        controller.show()
        engine.answer()
        #expect(engine.live.isEmpty && !controller.isHidden)
    }

    @Test func rapidTogglingLeavesOneRestriction() {
        for _ in 0..<21 { controller.toggle() }
        engine.answer()
        #expect(controller.isHidden && engine.live.count == 1)
    }

    @Test func changingKeptAppsSwapsWithoutAGap() {
        controller.hide(); engine.answer()
        preferences.keptApps = ["a"]
        controller.refresh()
        #expect(engine.live == [1])
        engine.answer()
        #expect(engine.live == [2])
    }

    @Test func failureLeavesIconsVisibleAndExplains() {
        controller.hide(); engine.answer(fail: true)
        #expect(!controller.isHidden && controller.problem != nil)
        controller.hide(); engine.answer()
        #expect(controller.isHidden && controller.problem == nil)
    }

    @Test func refusesOutsideApplications() {
        let stray = HidingController(preferences: preferences, engine: engine, ownBundleID: "me",
                                     isInApplications: false, schedule: clock.schedule)
        stray.hide()
        #expect(!stray.isHidden && stray.problem != nil && engine.lists.isEmpty)
    }
}

struct CatalogTests {
    @Test func skipsAppleHelpersAndUpdaters() {
        func ok(_ id: String, _ path: String) -> Bool { AppCatalog.isCandidate(id: id, path: path, policy: .accessory) }
        #expect(ok("io.getpurge.app", "/Applications/Purge.app"))
        #expect(!ok("com.apple.Siri", "/System/Library/CoreServices/Siri.app"))
        #expect(!ok("notion.id.helper", "/Applications/Notion.app/Contents/Frameworks/Notion Helper.app"))
        #expect(!ok("sparkle", "/Users/me/Library/Caches/x/Updater.app"))
    }

    @Test func flagsAppsStartedWhileInstalling() {
        #expect(AppCatalog.startedWhileInstalling(started: 1000, bundleChanged: 1000))
        #expect(AppCatalog.startedWhileInstalling(started: 1000, bundleChanged: 5000))
        #expect(!AppCatalog.startedWhileInstalling(started: 1000, bundleChanged: 900))
    }

    @Test func dockAppsNeedASavedIcon() {
        #expect(!AppCatalog.isLikely(path: "/Applications/WhatsApp.app", policy: .regular, savedIcon: false))
        #expect(AppCatalog.isLikely(path: "/Applications/Claude.app", policy: .regular, savedIcon: true))
    }
}

struct ActivityTests {
    typealias Window = MenuBarActivity.Window
    @Test func noticesMenusAndPopovers() {
        let menu = Window(id: 1, level: 101, frame: CGRect(x: 0, y: 30, width: 200, height: 300))
        let popover = Window(id: 2, level: 25, frame: CGRect(x: 0, y: 34, width: 320, height: 400))
        let bar = Window(id: 3, level: 24, frame: CGRect(x: 0, y: 0, width: 2560, height: 30))
        #expect(MenuBarActivity.hasOpenPanel([menu], ignoring: []))
        #expect(MenuBarActivity.hasOpenPanel([popover], ignoring: []))
        #expect(!MenuBarActivity.hasOpenPanel([popover], ignoring: [2]))
        #expect(!MenuBarActivity.hasOpenPanel([bar], ignoring: []))
    }
}

struct ClockTests {
    @Test func longerClocksGetWiderZones() {
        func span(_ values: [String: Any]) -> CGFloat {
            let defaults = UserDefaults(suiteName: "TidybarClock-\(UUID())")!
            values.forEach { defaults.set($1, forKey: $0) }
            return ClockClickWatcher.clockSpan(settings: defaults, locale: Locale(identifier: "en_US"))
        }
        let short = span(["ShowDate": 2, "ShowDayOfWeek": false, "ShowAMPM": false])
        let long = span(["ShowDate": 1, "ShowDayOfWeek": true, "ShowAMPM": true, "ShowSeconds": true])
        #expect(short > 40 && long > short + 60)
    }
}
