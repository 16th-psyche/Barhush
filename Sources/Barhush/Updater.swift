import AppKit
import CryptoKit
import Observation
import Security

/// A published version, as GitHub describes it.
struct Release: Equatable {
    let version: String
    let archive: URL
    let signature: URL

    /// nil when the release carries no update for this app, such as one with only a disk image.
    init?(json: Data) {
        struct Answer: Decodable {
            struct Asset: Decodable { let name: String, browser_download_url: URL }
            let tag_name: String
            let assets: [Asset]
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: json) else { return nil }
        let version = answer.tag_name.hasPrefix("v") ? String(answer.tag_name.dropFirst()) : answer.tag_name
        func asset(_ name: String) -> URL? { answer.assets.first { $0.name == name }?.browser_download_url }
        guard Version(version) != nil, let archive = asset("Barhush-\(version).zip"),
              let signature = asset("Barhush-\(version).zip.sig") else { return nil }
        (self.version, self.archive, self.signature) = (version, archive, signature)
    }
}

struct Version: Comparable {
    private let parts: [Int]

    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
        self.parts = parts.compactMap { $0 }
    }

    private func part(_ index: Int) -> Int { index < parts.count ? parts[index] : 0 }
    static func == (a: Version, b: Version) -> Bool { !(a < b) && !(b < a) }
    static func < (a: Version, b: Version) -> Bool {
        for index in 0..<max(a.parts.count, b.parts.count) where a.part(index) != b.part(index) {
            return a.part(index) < b.part(index)
        }
        return false
    }
}

enum UpdateError: LocalizedError {
    case badAnswer, untrusted, wrongApp, cannotReplace

    var errorDescription: String? {
        switch self {
        case .badAnswer: "GitHub didn’t give a usable answer. Try again later."
        case .untrusted: "The download failed its safety check, so it wasn’t installed."
        case .wrongApp: "The download isn’t a newer Barhush, so it wasn’t installed."
        case .cannotReplace: "macOS didn’t let Barhush replace itself. Install the new version by hand."
        }
    }
}

/// Finds, checks and installs new versions. This is the only part of Barhush that goes online.
@MainActor @Observable
final class Updater {
    enum State: Equatable {
        case idle, checking, upToDate, installing
        case available(Release)
        case failed(String)
    }

    private(set) var state = State.idle
    /// False while a restart would get in the user's way.
    @ObservationIgnored var canRestart: () -> Bool = { true }

    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let feed: URL
    @ObservationIgnored private let currentVersion: String
    @ObservationIgnored private let fetch: (URL) async throws -> Data
    @ObservationIgnored private let install: (Data, Data) async throws -> Void
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var timer: Timer?
    /// A version that couldn't be installed. Automatic updates leave it alone until Barhush restarts.
    @ObservationIgnored private var gaveUpOn: String?

    static let downloadPage = URL(string: "https://github.com/16th-psyche/Barhush/releases/latest")!
    static let interval: TimeInterval = 24 * 60 * 60

    init(preferences: Preferences,
         feed: URL = UpdateInstaller.feed,
         currentVersion: String = Updater.ownVersion,
         now: @escaping () -> Date = Date.init,
         fetch: @escaping (URL) async throws -> Data = Updater.download,
         install: @escaping (Data, Data) async throws -> Void = UpdateInstaller.installAndRestart) {
        self.preferences = preferences
        self.feed = feed
        self.currentVersion = currentVersion
        self.now = now
        self.fetch = fetch
        self.install = install
    }

    nonisolated static var ownVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Looks in every minute. That costs nothing, and goes online at most once a day.
    func start() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.tick() } }
        }
        timer.tolerance = 20
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func tick() async {
        guard preferences.updatesAutomatically else { return }
        if isDue { await check() }
        if case .available(let release) = state, release.version != gaveUpOn, canRestart() {
            await installUpdate()
        }
    }

    private var isDue: Bool {
        guard state != .checking, state != .installing else { return false }
        guard let last = preferences.lastUpdateCheck else { return true }
        // A date in the future means the clock was changed.
        return last > now() || now().timeIntervalSince(last) >= Self.interval
    }

    func check() async {
        guard state != .checking, state != .installing else { return }
        state = .checking
        // Counts even when it fails, so a problem never turns into a request every minute.
        preferences.lastUpdateCheck = now()
        do {
            guard let release = Release(json: try await fetch(feed)), let latest = Version(release.version),
                  let current = Version(currentVersion) else { throw UpdateError.badAnswer }
            state = latest > current ? .available(release) : .upToDate
        } catch is UpdateError {
            state = .failed(UpdateError.badAnswer.localizedDescription)
        } catch {
            state = .failed("Couldn’t reach GitHub. Check your connection and try again.")
        }
    }

    /// Ends with Barhush restarting, or with the reason it couldn't.
    func installUpdate() async {
        guard case .available(let release) = state else { return }
        state = .installing
        do {
            let signature = try await fetch(release.signature)
            let archive = try await fetch(release.archive)
            try await install(archive, signature)
        } catch {
            gaveUpOn = release.version
            NSLog("Barhush: update failed: %@", String(describing: error))
            state = .failed((error as? UpdateError)?.localizedDescription
                            ?? "The download didn’t finish. Check your connection and try again.")
        }
    }

    /// No cookies, no cache, and nothing in the request about this Mac.
    static func download(_ url: URL) async throws -> Data {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpAdditionalHeaders = ["User-Agent": "Barhush", "Accept-Language": "en"]
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.badAnswer }
        return data
    }
}

/// Replaces the running app. Barhush has no Apple developer signature, so a download
/// counts as ours only when it's signed with the key whose public half is in Info.plist.
enum UpdateInstaller {
    static var feed: URL {
        (Bundle.main.object(forInfoDictionaryKey: "BHUpdateFeed") as? String).flatMap(URL.init)
            ?? URL(string: "https://api.github.com/repos/16th-psyche/Barhush/releases/latest")!
    }

    static func isTrusted(_ archive: Data, signature: Data, publicKey: String?) -> Bool {
        guard let publicKey, let raw = Data(base64Encoded: publicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
              let text = String(data: signature, encoding: .utf8),
              let bytes = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return key.isValidSignature(bytes, for: archive)
    }

    /// The signature alone would also accept an old version of ours, with its old bugs.
    static func isUpdate(_ info: [String: Any]?, bundleID: String?, currentVersion: String) -> Bool {
        guard let bundleID, info?["CFBundleIdentifier"] as? String == bundleID,
              let new = (info?["CFBundleShortVersionString"] as? String).flatMap(Version.init),
              let current = Version(currentVersion) else { return false }
        return new > current
    }

    static func installAndRestart(_ archive: Data, _ signature: Data) async throws {
        let key = Bundle.main.object(forInfoDictionaryKey: "BHUpdateKey") as? String
        guard isTrusted(archive, signature: signature, publicKey: key) else { throw UpdateError.untrusted }

        let current = Bundle.main.bundleURL, files = FileManager.default
        guard let folder = try? files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                          appropriateFor: current, create: true) else { throw UpdateError.cannotReplace }
        do {
            let zip = folder.appending(path: "update.zip"), new = folder.appending(path: "Barhush.app")
            try archive.write(to: zip)
            try await run("/usr/bin/ditto", "-x", "-k", zip.path, folder.path)
            let info = NSDictionary(contentsOf: new.appending(path: "Contents/Info.plist")) as? [String: Any]
            guard isUpdate(info, bundleID: Bundle.main.bundleIdentifier, currentVersion: Updater.ownVersion),
                  isIntact(new) else { throw UpdateError.wrongApp }
            // Both copies trade places in one step, so there's never a moment without a working app.
            guard renamex_np(new.path, current.path, UInt32(RENAME_SWAP)) == 0 else { throw UpdateError.cannotReplace }
            do { try restart(current, old: new, folder: folder) } catch {
                _ = renamex_np(new.path, current.path, UInt32(RENAME_SWAP))
                throw UpdateError.cannotReplace
            }
        } catch {
            try? files.removeItem(at: folder)
            throw error
        }
        await MainActor.run { NSApp.terminate(nil) }
    }

    private static func isIntact(_ app: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), nil) == errSecSuccess
    }

    private static func run(_ tool: String, _ arguments: String...) async throws {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            process.terminationHandler = {
                $0.terminationStatus == 0 ? done.resume() : done.resume(throwing: UpdateError.wrongApp)
            }
            do { try process.run() } catch { done.resume(throwing: error) }
        }
    }

    /// Opens the new copy once this one has quit. The pause lets macOS register it first:
    /// an app opened too soon can go unrecognised, and its chevron would be hidden with the
    /// rest. If the new copy won't open, the old one comes back.
    private static func restart(_ app: URL, old: URL, folder: URL) throws {
        let script = """
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        register=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
        "$register" -f "$2"; sleep 4
        if ! open "$2"; then
          mv "$2" "$4/failed.app" && mv "$3" "$2" && "$register" -f "$2"; sleep 4
          open "$2"
        fi
        "$register" -u "$3" 2>/dev/null
        rm -rf "$4"
        """
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", script, "sh", "\(ProcessInfo.processInfo.processIdentifier)", app.path, old.path, folder.path]
        try process.run()
    }
}
