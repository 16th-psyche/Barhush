import Foundation
import Observation

enum ChevronStyle: String, CaseIterable, Identifiable {
    case chevron, triangle, circle, dot
    var id: String { rawValue }

    var name: String {
        switch self {
        case .chevron: "Chevron"
        case .triangle: "Triangle"
        case .circle: "Circle"
        case .dot: "Dot"
        }
    }

    func symbol(hidden: Bool) -> String {
        switch self {
        case .chevron: hidden ? "chevron.left" : "chevron.right"
        case .triangle: hidden ? "arrowtriangle.left.fill" : "arrowtriangle.right.fill"
        case .circle: hidden ? "chevron.left.circle.fill" : "chevron.right.circle.fill"
        case .dot: hidden ? "circle.fill" : "circle"
        }
    }

    var pointSize: CGFloat {
        switch self {
        case .chevron: 11
        case .triangle: 9
        case .circle: 13
        case .dot: 7
        }
    }
}

/// Everything the user can change, saved as it changes.
@Observable
final class Preferences {
    static let hideDelays: [Int] = [0, 5, 10, 30, 60]

    @ObservationIgnored private let defaults: UserDefaults

    /// Bundle ids of apps that stay in the menu bar while the rest is hidden.
    var keptApps: Set<String> { didSet { defaults.set(keptApps.sorted(), forKey: "keptApps") } }
    /// Apple items (by system id) that hide along with the apps.
    var hiddenSystemItems: Set<Int> {
        didSet { defaults.set(hiddenSystemItems.sorted(), forKey: "hiddenSystemItems") }
    }
    /// Seconds until shown icons hide again. 0 means never.
    var hideDelay: Int { didSet { defaults.set(hideDelay, forKey: "hideDelay") } }
    var chevronStyle: ChevronStyle { didSet { defaults.set(chevronStyle.rawValue, forKey: "chevronStyle") } }
    var updatesAutomatically: Bool {
        didSet { defaults.set(updatesAutomatically, forKey: "updatesAutomatically") }
    }
    var lastUpdateCheck: Date? { didSet { defaults.set(lastUpdateCheck, forKey: "lastUpdateCheck") } }
    var hasLaunchedBefore: Bool { didSet { defaults.set(hasLaunchedBefore, forKey: "hasLaunchedBefore") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        keptApps = Set(defaults.stringArray(forKey: "keptApps") ?? [])
        hiddenSystemItems = Set(defaults.array(forKey: "hiddenSystemItems") as? [Int] ?? [])
        hideDelay = defaults.object(forKey: "hideDelay") as? Int ?? 10
        chevronStyle = defaults.string(forKey: "chevronStyle").flatMap(ChevronStyle.init) ?? .chevron
        updatesAutomatically = defaults.object(forKey: "updatesAutomatically") as? Bool ?? true
        lastUpdateCheck = defaults.object(forKey: "lastUpdateCheck") as? Date
        hasLaunchedBefore = defaults.bool(forKey: "hasLaunchedBefore")
    }
}
