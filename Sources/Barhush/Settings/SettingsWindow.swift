import AppKit
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let preferences: Preferences
    private let controller: HidingController
    private let catalog = AppCatalog()
    private let login = LoginItem()
    private let updater: Updater
    private var window: NSWindow?

    init(preferences: Preferences, controller: HidingController, updater: Updater) {
        self.preferences = preferences
        self.controller = controller
        self.updater = updater
    }

    var isOpen: Bool { window != nil }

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

    /// The list of apps can grow while Settings is open. Keep all of the window on screen.
    func windowDidResize(_ notification: Notification) {
        guard let window, let room = window.screen?.visibleFrame, window.frame.minY < room.minY else { return }
        window.setFrameOrigin(CGPoint(x: window.frame.minX, y: min(room.minY, room.maxY - window.frame.height)))
    }

    /// Nothing of Settings stays in memory once it's closed.
    func windowWillClose(_ notification: Notification) { window = nil }

    private func makeWindow() -> NSWindow {
        // The screen the user just clicked on.
        let screen = NSScreen.screens.first { $0.frame.insetBy(dx: 0, dy: -1).contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let room = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 720)
        let view = SettingsView(preferences: preferences, controller: controller, catalog: catalog, login: login,
                                updater: updater, maxHeight: room.height - 60)
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = .preferredContentSize
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.title = "Barhush Settings"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        // SwiftUI sizes the window only after it opens, growing it downwards. Size it first, then centre it.
        window.layoutIfNeeded()
        window.setContentSize(hosting.view.fittingSize)
        window.layoutIfNeeded()
        window.setFrameOrigin(CGPoint(x: (room.midX - window.frame.width / 2).rounded(),
                                      y: (room.midY - window.frame.height / 2).rounded()))
        return window
    }

    /// Without a menu, ⌘W and ⌘Q would do nothing in the Settings window.
    private static func makeMainMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m")
        app.addItem(withTitle: "Quit Barhush", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let main = NSMenu(), holder = NSMenuItem()
        holder.submenu = app
        main.addItem(holder)
        return main
    }
}
