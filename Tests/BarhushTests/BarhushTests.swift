import AppKit
import CryptoKit
import Testing
@testable import Barhush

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
        preferences = Preferences(defaults: UserDefaults(suiteName: "BarhushTests-\(UUID())")!)
        controller = HidingController(preferences: preferences, engine: engine, ownBundleID: "me",
                                      isInApplications: true, schedule: clock.schedule)
    }

    @Test func hidesEverythingExceptBarhushAndKeptItems() {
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
            let defaults = UserDefaults(suiteName: "BarhushClock-\(UUID())")!
            values.forEach { defaults.set($1, forKey: $0) }
            return ClockClickWatcher.clockSpan(settings: defaults, locale: Locale(identifier: "en_US"))
        }
        let short = span(["ShowDate": 2, "ShowDayOfWeek": false, "ShowAMPM": false])
        let long = span(["ShowDate": 1, "ShowDayOfWeek": true, "ShowAMPM": true, "ShowSeconds": true])
        #expect(short > 40 && long > short + 60)
    }
}

@MainActor
struct UpdateTests {
    let preferences = Preferences(defaults: UserDefaults(suiteName: "BarhushTests-\(UUID())")!)
    static let feed = URL(string: "https://example.com/latest")!

    static func answer(_ version: String) -> Data {
        let zip = "Barhush-\(version).zip"
        return Data("""
        {"tag_name": "v\(version)", "assets": [
          {"name": "\(zip)", "browser_download_url": "https://example.com/\(zip)"},
          {"name": "\(zip).sig", "browser_download_url": "https://example.com/\(zip).sig"}]}
        """.utf8)
    }

    final class Log { var fetched: [URL] = []; var installs = 0; var date = Date(timeIntervalSince1970: 1_000_000) }

    func updater(_ log: Log, latest: String = "1.1", installFails: Bool = false) -> Updater {
        Updater(preferences: preferences, feed: Self.feed, currentVersion: "1.0", now: { log.date },
                fetch: { log.fetched.append($0); return $0 == Self.feed ? Self.answer(latest) : Data() },
                install: { _, _ in log.installs += 1; if installFails { throw UpdateError.cannotReplace } })
    }

    @Test func comparesVersionsByNumber() throws {
        func v(_ text: String) throws -> Version { try #require(Version(text)) }
        #expect(try v("1.10") > v("1.9"))
        #expect(try v("2") > v("1.9.9"))
        #expect(try v("1.0") == v("1.0.0"))
        #expect(Version("1.0-beta") == nil && Version("") == nil && Version("1..2") == nil)
    }

    @Test func ignoresReleasesWithoutASignedArchive() {
        #expect(Release(json: Self.answer("1.1"))?.version == "1.1")
        #expect(Release(json: Data(#"{"tag_name": "v1.1", "assets": []}"#.utf8)) == nil)
        #expect(Release(json: Data("<html>".utf8)) == nil)
    }

    @Test func trustsOnlyOurSignature() throws {
        let ours = Curve25519.Signing.PrivateKey(), theirs = Curve25519.Signing.PrivateKey()
        let key = ours.publicKey.rawRepresentation.base64EncodedString(), archive = Data("app".utf8)
        func sign(_ key: Curve25519.Signing.PrivateKey) throws -> Data {
            Data((try key.signature(for: archive).base64EncodedString() + "\n").utf8)
        }
        #expect(UpdateInstaller.isTrusted(archive, signature: try sign(ours), publicKey: key))
        #expect(!UpdateInstaller.isTrusted(archive, signature: try sign(theirs), publicKey: key))
        #expect(!UpdateInstaller.isTrusted(Data("bad".utf8), signature: try sign(ours), publicKey: key))
        #expect(!UpdateInstaller.isTrusted(archive, signature: Data(), publicKey: key))
        #expect(!UpdateInstaller.isTrusted(archive, signature: try sign(ours), publicKey: nil))
    }

    @Test func refusesOtherAppsAndOlderVersions() {
        func ok(_ id: String, _ version: String) -> Bool {
            UpdateInstaller.isUpdate(["CFBundleIdentifier": id, "CFBundleShortVersionString": version],
                                     bundleID: "me", currentVersion: "1.1")
        }
        #expect(ok("me", "1.2"))
        #expect(!ok("other", "1.2") && !ok("me", "1.1") && !ok("me", "1.0"))
        #expect(!UpdateInstaller.isUpdate(nil, bundleID: "me", currentVersion: "1.1"))
    }

    @Test func checksOnceADayAndInstallsWhenOutOfTheWay() async {
        let log = Log(), updater = updater(log)
        var free = false
        updater.canRestart = { free }
        await updater.tick(); await updater.tick()
        #expect(log.fetched == [Self.feed] && log.installs == 0)
        free = true
        await updater.tick()
        #expect(log.installs == 1)
    }

    @Test func looksAgainAfterADayOrAClockChange() async {
        let log = Log(), updater = updater(log, latest: "1.0")
        await updater.tick()
        #expect(updater.state == .upToDate)
        log.date += Updater.interval - 1; await updater.tick()
        #expect(log.fetched.count == 1)
        log.date += 1; await updater.tick()
        #expect(log.fetched.count == 2)
        log.date -= 10 * Updater.interval; await updater.tick()
        #expect(log.fetched.count == 3)
    }

    @Test func staysOfflineWhenTurnedOff() async {
        preferences.updatesAutomatically = false
        let log = Log(), updater = updater(log)
        await updater.tick()
        #expect(log.fetched.isEmpty)
        await updater.check(); await updater.tick()
        #expect(log.fetched == [Self.feed] && log.installs == 0)
        await updater.installUpdate()
        #expect(log.installs == 1)
    }

    @Test func doesNotRetryAFailedInstallByItself() async {
        let log = Log(), updater = updater(log, installFails: true)
        await updater.tick()
        #expect(log.installs == 1 && updater.state == .failed(UpdateError.cannotReplace.localizedDescription))
        log.date += Updater.interval; await updater.tick()
        #expect(log.installs == 1)
    }
}
