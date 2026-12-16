import AppKit

/// The only thing Tidybar puts in the menu bar.
final class ChevronItem: NSObject {
    var onClick: (() -> Void)?
    var onOpenSettings: (() -> Void)?

    private let item: NSStatusItem

    override init() {
        // A large distance from the right edge puts the chevron at the left end of the
        // icons. Only a starting point: macOS remembers where it is ⌘-dragged.
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Chevron": 5000])
        item = NSStatusBar.system.statusItem(withLength: 20)
        super.init()
        item.autosaveName = "Chevron"
        item.isVisible = true  // It's the only way back to the icons, so it can't be dragged away for good.
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    func update(hidden: Bool, style: ChevronStyle) {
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
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Tidybar", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openSettings() { onOpenSettings?() }
}
