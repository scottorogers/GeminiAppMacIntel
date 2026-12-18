import AppKit
import Carbon

@MainActor
@main
final class LauncherAppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = LauncherAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private let gui = GUIAppController()
    private let keys = GlobalHotKeyManager()
    private let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 405, height: 235),
                                 styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    private var status: NSStatusItem?
    private var counts = [0, 0, 0]
    private var labels: [NSTextField] = []
    private var active: [Bool] = []
    private let shortcuts: [ShortcutDescriptor] = [
        .openApp, .openMinichat,
        .init(id: "alternateMini", keyCode: UInt32(kVK_ANSI_G), modifierFlags: [.control, .option], name: "Mini Chat")
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panel.title = "GeminiIntel Shortcuts"
        panel.isReleasedWhenClosed = false
        panel.center()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = panel.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
                                     stack.centerYAnchor.constraint(equalTo: content.centerYAnchor)])
        let heading = NSTextField(labelWithString: "Global shortcuts")
        heading.font = .boldSystemFont(ofSize: 16)
        stack.addArrangedSubview(heading)
        for (index, shortcut) in shortcuts.enumerated() {
            let label = NSTextField(labelWithString: "")
            labels.append(label)
            stack.addArrangedSubview(label)
            let success = keys.register(shortcut, exclusive: index != 0) { [weak self] in
                guard let self else { return }
                self.counts[index] += 1
                self.refresh(index)
                if index == 0 { self.full() } else { self.mini() }
            }
            active.append(success)
            refresh(index)
        }
        let actions = NSStackView(views: [
            NSButton(title: "Full Gemini", target: self, action: #selector(full)),
            NSButton(title: "Mini Chat", target: self, action: #selector(mini)),
            NSButton(title: "Quit Launcher", target: self, action: #selector(quit))
        ])
        stack.addArrangedSubview(actions)
        stack.addArrangedSubview(NSTextField(labelWithString: "Close this window to keep shortcuts active."))
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status = item
        item.button?.title = "G⌨"
        let menu = NSMenu()
        menu.addItem(withTitle: "Mini Chat", action: #selector(mini), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Full Gemini", action: #selector(full), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Shortcut Status", action: #selector(show), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit Launcher", action: #selector(quit), keyEquivalent: "").target = self
        item.menu = menu
        show()
    }

    private func refresh(_ index: Int) {
        let combo = index == 2 ? "⌃⌥G" : shortcuts[index].displayString
        let destination = index == 0 ? "Full Gemini" : "Mini Chat"
        let mode = index == 0 ? "Shared" : "Active"
        let state = active[index] ? "\(mode) · \(counts[index]) presses" : "Unavailable"
        labels[index].stringValue = "\(combo)    \(destination)    \(state)"
    }

    @objc private func show() {
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }
    @objc private func full() { gui.openApp() }
    @objc private func mini() { gui.openMinichat() }
    @objc private func quit() { NSApp.terminate(nil) }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { keys.unregisterAll() }
}
