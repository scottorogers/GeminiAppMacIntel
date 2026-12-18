
import AppKit

@MainActor
final class AppMenu: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let windowManager: WindowManager
    private let appState: AppState
    private let permissionsService: PermissionsServiceImpl

    init(
        windowManager: WindowManager,
        appState: AppState,
        permissionsService: PermissionsServiceImpl
    ) {
        self.windowManager = windowManager
        self.appState = appState
        self.permissionsService = permissionsService
    }

    private lazy var shortcuts = GlobalHotKeyManager()
    private var shortcutMonitor: Any?

    func stopHelper() {
        if let shortcutMonitor { NSEvent.removeMonitor(shortcutMonitor) }
        shortcutMonitor = nil
        shortcuts.unregisterAll()
    }

    @objc private func toggleHelper(_ item: NSMenuItem) {
        if item.state == .on {
            stopHelper()
            item.state = .off
            return
        }
        let full = shortcuts.register(.openApp) { [weak self] in self?.openApp() }
        let mini = shortcuts.register(.openMinichat) { [weak self] in self?.openMinichat() }
        guard full && mini else {
            stopHelper()
            let alert = NSAlert()
            alert.messageText = "Global shortcut conflict"
            alert.informativeText = "Could not register " + [full ? nil : "⌥Space", mini ? nil : "⇧⌥Space"].compactMap { $0 }.joined(separator: " and ") + ". Both shortcuts are off."
            alert.runModal()
            return
        }
        // Directly targeted key events can bypass Carbon when the app is frontmost.
        shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 49, !event.isARepeat else { return event }
            switch event.modifierFlags.intersection([.command, .control, .option, .shift]) {
            case [.option]: self?.openApp()
            case [.option, .shift]: self?.openMinichat()
            default: return event
            }
            return nil
        }
        item.state = .on
    }

    @objc private func checkBrowser() {
        guard let window = NSApp.keyWindow else { return }
        NotificationCenter.default.post(name: GeminiBrowser.localCheck, object: window)
    }

    func install() {
        if let button = statusItem.button {
            button.title = "Gemini"
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Gemini", action: #selector(openApp), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Open Mini Chat", action: #selector(openMinichat), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Permissions Summary", action: #selector(showPermissionsSummary), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit GeminiIntel", action: #selector(quit), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }

        statusItem.menu = menu
        let main = NSMenu()
        let app = NSMenu()
        main.addItem(withTitle: "GeminiIntel", action: nil, keyEquivalent: "").submenu = app
        app.addItem(withTitle: "Global Shortcuts (⌥Space, ⇧⌥Space)", action: #selector(toggleHelper(_:)), keyEquivalent: "").target = self
        app.addItem(withTitle: "Permissions Summary", action: #selector(showPermissionsSummary), keyEquivalent: "").target = self
        app.addItem(withTitle: "Local Media and Download Check", action: #selector(checkBrowser), keyEquivalent: "").target = self
        app.addItem(.separator())
        app.addItem(withTitle: "Quit GeminiIntel", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        for (title, action, key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        let windows = NSMenu(title: "Window")
        main.addItem(withTitle: "Window", action: nil, keyEquivalent: "").submenu = windows
        windows.addItem(withTitle: "Open Gemini", action: #selector(openApp), keyEquivalent: "1").target = self
        windows.addItem(withTitle: "Mini Chat", action: #selector(openMinichat), keyEquivalent: "2").target = self
        windows.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = main
    }

    @objc private func openApp() {
        windowManager.openApp(route: .home)
    }

    @objc private func openMinichat() {
        windowManager.openMinichat()
    }

    @objc private func showPermissionsSummary() {
        let summary = permissionsService.currentSummary()
        appState.lastLauncherEvent = summary
        let alert = NSAlert()
        alert.messageText = "Permissions Summary"
        alert.informativeText = summary
        alert.runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
