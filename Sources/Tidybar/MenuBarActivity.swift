import AppKit

/// Answers "is the user doing something in the menu bar?" Window positions and
/// levels are public, so this needs no Screen Recording permission.
final class MenuBarActivity {
    struct Window {
        var id: Int
        var level: Int
        var frame: CGRect  // top-left origin
        var isNotificationCenter = false
        var isOurs = false
    }

    private var ignored: Set<Int> = []

    /// Remember overlays that were already up, so a permanent one can't block hiding forever.
    func noteExistingWindows() {
        ignored = Set(Self.onScreenWindows().map(\.id))
    }

    var isBusy: Bool {
        Self.pointerIsInMenuBar() || NSEvent.pressedMouseButtons != 0
            || Self.hasOpenPanel(Self.onScreenWindows(), ignoring: ignored)
    }

    static func hasOpenPanel(_ windows: [Window], ignoring ignored: Set<Int>) -> Bool {
        windows.contains { window in
            guard !window.isOurs, !ignored.contains(window.id) else { return false }
            if window.level == Int(CGWindowLevelForKey(.popUpMenuWindow)) { return true }
            if window.isNotificationCenter { return window.frame.height > 200 }
            // A popover hanging from the menu bar, such as a calendar.
            return window.level > 0 && (0..<60).contains(window.frame.minY)
                && window.frame.height > 60 && window.frame.width < 900
        }
    }

    private static func pointerIsInMenuBar() -> Bool {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.contains { screen in
            screen.frame.insetBy(dx: 0, dy: -1).contains(point) && point.y >= screen.visibleFrame.maxY
        }
    }

    private static func onScreenWindows() -> [Window] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        let notificationCenter = NSRunningApplication
            .runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first?.processIdentifier
        return (list as? [[CFString: Any]] ?? []).compactMap { info in
            guard let id = info[kCGWindowNumber] as? Int, let level = info[kCGWindowLayer] as? Int, level > 0,
                  let pid = info[kCGWindowOwnerPID] as? pid_t,
                  let bounds = info[kCGWindowBounds] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return Window(id: id, level: level, frame: frame,
                          isNotificationCenter: pid == notificationCenter,
                          isOurs: pid == ProcessInfo.processInfo.processIdentifier)
        }
    }
}
