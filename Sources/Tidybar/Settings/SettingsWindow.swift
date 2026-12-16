import AppKit
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let preferences: Preferences
    private let controller: HidingController
    private let catalog = AppCatalog()
    private let login = LoginItem()
    private var window: NSWindow?

    init(preferences: Preferences, controller: HidingController) {
        self.preferences = preferences
        self.controller = controller
    }

    func show() {
        catalog.refresh(kept: preferences.keptApps)
        login.refresh()
        let window = window ?? makeWindow()
        self.window = window
        NSApp.mainMenu = NSApp.mainMenu ?? Self.makeMainMenu()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// Apps may have started or quit while Settings was in the background.
    func windowDidBecomeKey(_ notification: Notification) {
        catalog.refresh(kept: preferences.keptApps)
        login.refresh()
    }

    /// Nothing of Settings stays in memory once it's closed.
    func windowWillClose(_ notification: Notification) { window = nil }

    private func makeWindow() -> NSWindow {
        let view = SettingsView(preferences: preferences, controller: controller, catalog: catalog, login: login)
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = .preferredContentSize
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.title = "Tidybar Settings"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    /// Without a menu, ⌘W and ⌘Q would do nothing in the Settings window.
    private static func makeMainMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m")
        app.addItem(withTitle: "Quit Tidybar", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let main = NSMenu(), holder = NSMenuItem()
        holder.submenu = app
        main.addItem(holder)
        return main
    }
}
