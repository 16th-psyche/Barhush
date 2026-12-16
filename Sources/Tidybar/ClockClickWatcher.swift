import AppKit

/// While icons are hidden macOS ignores clicks on the clock. This notices such a
/// click so the icons can come back and the next click opens Notification Center.
/// It listens only while icons are hidden. Mouse clicks need no permission to observe.
final class ClockClickWatcher {
    var onClick: (() -> Void)?
    private var monitor: Any?

    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            if isActive {
                monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
                    if Self.isOverClock(NSEvent.mouseLocation) { self?.onClick?() }
                }
            } else if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }

    private static func isOverClock(_ point: CGPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.insetBy(dx: 0, dy: -1).contains(point) })
        else { return false }
        return point.y >= screen.visibleFrame.maxY && point.x >= screen.frame.maxX - clockSpan()
    }

    /// Distance from the screen's right edge to the clock's left edge. The clock is
    /// always last, so measuring its text is enough.
    static func clockSpan(settings: UserDefaults? = UserDefaults(suiteName: "com.apple.menuextra.clock"),
                          locale: Locale = .autoupdatingCurrent) -> CGFloat {
        let trailingMargin: CGFloat = 20, slack: CGFloat = 6
        if settings?.bool(forKey: "IsAnalog") == true { return trailingMargin + 22 + slack }
        func flag(_ key: String, _ fallback: Bool) -> Bool { settings?.object(forKey: key) as? Bool ?? fallback }
        var template = flag("ShowSeconds", false) ? "jmmss" : "jmm"
        if flag("ShowDayOfWeek", true) { template = "EEE" + template }
        if settings?.integer(forKey: "ShowDate") != 2 { template = "dMMM" + template }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        if !flag("ShowAMPM", true) {
            formatter.dateFormat = formatter.dateFormat.filter { $0 != "a" }.trimmingCharacters(in: .whitespaces)
        }
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .medium)
        let width = (formatter.string(from: Date()) as NSString).size(withAttributes: [.font: font]).width
        return trailingMargin + width.rounded(.up) + slack
    }
}
