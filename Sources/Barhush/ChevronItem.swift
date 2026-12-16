import AppKit

/// The only thing Barhush puts in the menu bar.
final class ChevronItem: NSObject {
    var onClick: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onCheckForUpdates: (() -> Void)?

    private var item: NSStatusItem!
    private var hidden = false
    private var placement = 0
    private var style = ChevronStyle.chevron

    override init() {
        super.init()
        placeAtLeftEnd()
    }

    /// Puts the chevron left of every other icon, where macOS adds items it hasn't seen
    /// before. It remembers positions by name, so each placement uses a new one. Apps that
    /// start later line up to its left, so this runs again whenever the icons appear.
    func placeAtLeftEnd() {
        if let item { NSStatusBar.system.removeStatusItem(item) }
        item = NSStatusBar.system.statusItem(withLength: 20)
        placement += 1
        item.autosaveName = "Chevron-\(ProcessInfo.processInfo.processIdentifier)-\(placement)"
        item.isVisible = true  // It's the only way back to the icons, so it can't be dragged away for good.
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        update(hidden: hidden, style: style)
    }

    func update(hidden: Bool, style: ChevronStyle) {
        (self.hidden, self.style) = (hidden, style)
        let label = hidden ? "Show hidden icons" : "Hide icons"
        let image = NSImage(systemSymbolName: style.symbol(hidden: hidden), accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: style.pointSize, weight: .semibold))
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            onClick?()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Barhush", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openSettings() { onOpenSettings?() }
    @objc private func checkForUpdates() { onCheckForUpdates?() }
}
