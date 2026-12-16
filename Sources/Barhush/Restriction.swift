import Foundation
import MenuBarShim

/// What macOS is asked to leave in the menu bar. Everything else is hidden.
struct AllowList: Equatable {
    var systemItems: [Int]
    var bundles: [String]

    /// macOS ignores ids it doesn't use, so this covers items added later.
    static let allSystemItems = 0..<64
    /// The clock and Control Center always stay.
    static let permanentSystemItems: Set<Int> = [2, 8]

    init(own: String, keptApps: Set<String>, hiddenSystemItems: Set<Int>) {
        let hidden = hiddenSystemItems.subtracting(Self.permanentSystemItems)
        systemItems = Self.allSystemItems.filter { !hidden.contains($0) }
        bundles = [own] + keptApps.subtracting([own]).sorted()
    }
}

protocol RestrictionEngine: AnyObject {
    var isAvailable: Bool { get }
    func activate(_ list: AllowList, completion: @escaping (Result<Any, Error>) -> Void)
    func invalidate(_ handle: Any)
}

final class SystemRestrictionEngine: RestrictionEngine {
    var isAvailable: Bool { BHRestrictionIsAvailable() }

    func activate(_ list: AllowList, completion: @escaping (Result<Any, Error>) -> Void) {
        BHRestrictionActivate(list.systemItems.map { NSNumber(value: $0) }, list.bundles) { handle, error in
            if let handle {
                completion(.success(handle))
            } else {
                completion(.failure(error ?? CocoaError(.featureUnsupported)))
            }
        }
    }

    func invalidate(_ handle: Any) { BHRestrictionInvalidate(handle) }
}
