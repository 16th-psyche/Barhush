import AppKit
import Observation

struct MenuBarApp: Identifiable, Equatable {
    let id: String
    let name: String
    let url: URL
    /// macOS keeps an app visible only when it lives in the Applications folder.
    var canStayVisible: Bool { AppCatalog.canStayVisible(url.path) }
}

struct SystemItem: Identifiable, Equatable {
    let id: Int
    let name: String
    let symbol: String
    let key: String

    static let all: [SystemItem] = [
        .init(id: 6, name: "Wi-Fi", symbol: "wifi", key: "WiFi"),
        .init(id: 0, name: "Battery", symbol: "battery.75percent", key: "Battery"),
        .init(id: 5, name: "Sound", symbol: "speaker.wave.2.fill", key: "Sound"),
        .init(id: 1, name: "Bluetooth", symbol: "dot.radiowaves.left.and.right", key: "Bluetooth"),
        .init(id: 3, name: "Display", symbol: "sun.max.fill", key: "Display"),
        .init(id: 4, name: "Keyboard", symbol: "light.max", key: "KeyboardBrightness"),
        .init(id: 7, name: "Mirroring", symbol: "rectangle.on.rectangle", key: "ScreenMirroring"),
    ]
}

/// Works out which apps probably have a menu bar icon. Reading the bar itself
/// needs Accessibility, so this uses what any app may see: running apps, and the
/// `NSStatusItem` settings AppKit saves for apps that own an icon.
@Observable
final class AppCatalog {
    private(set) var likely: [MenuBarApp] = []
    private(set) var others: [MenuBarApp] = []
    private(set) var systemItems: [SystemItem] = []

    func refresh(kept: Set<String>) {
        var likely: [String: MenuBarApp] = [:], others: [String: MenuBarApp] = [:]
        for app in NSWorkspace.shared.runningApplications {
            guard let id = app.bundleIdentifier, let url = app.bundleURL, id != Bundle.main.bundleIdentifier,
                  Self.isCandidate(id: id, path: url.path, policy: app.activationPolicy) else { continue }
            let entry = MenuBarApp(id: id, name: Self.name(of: app.localizedName, url), url: url)
            let likes = Self.isLikely(path: url.path, policy: app.activationPolicy, savedIcon: Self.hasSavedIcon(id))
            if likes || kept.contains(id) { likely[id] = entry } else { others[id] = entry }
        }
        // A kept app that isn't running still belongs in the list.
        for id in kept where likely[id] == nil {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                likely[id] = MenuBarApp(id: id, name: Self.name(of: nil, url), url: url)
            }
        }
        self.likely = Self.sorted(likely)
        self.others = Self.sorted(others)
        let saved = UserDefaults(suiteName: "com.apple.controlcenter")
        systemItems = SystemItem.all.filter { saved?.bool(forKey: "NSStatusItem VisibleCC \($0.key)") == true }
    }

    // MARK: - Rules

    static func canStayVisible(_ path: String) -> Bool {
        path.hasPrefix("/Applications/") || path.hasPrefix("/System/")
    }

    static func isCandidate(id: String, path: String, policy: NSApplication.ActivationPolicy) -> Bool {
        guard policy != .prohibited, !id.hasPrefix("com.apple."), path.hasSuffix(".app") else { return false }
        let parent = (path as NSString).deletingLastPathComponent
        return !parent.contains(".app/") && !parent.hasSuffix(".app")
            && !path.contains("/Library/") && !path.contains("/.")
    }

    static func isLikely(path: String, policy: NSApplication.ActivationPolicy, savedIcon: Bool) -> Bool {
        if savedIcon { return true }
        return policy == .accessory && !path.hasPrefix("/Applications/Utilities/")
    }

    private static func hasSavedIcon(_ id: String) -> Bool {
        let file = URL.libraryDirectory.appending(path: "Preferences/\(id).plist")
        guard let saved = NSDictionary(contentsOf: file) else { return false }
        return saved.allKeys.contains { ($0 as? String)?.hasPrefix("NSStatusItem ") == true }
    }

    private static func name(of localized: String?, _ url: URL) -> String {
        localized ?? url.deletingPathExtension().lastPathComponent
    }

    private static func sorted(_ apps: [String: MenuBarApp]) -> [MenuBarApp] {
        apps.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
