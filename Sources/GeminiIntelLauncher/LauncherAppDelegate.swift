
import AppKit
import Foundation

@MainActor
@main
final class LauncherAppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = LauncherAppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private let guiAppController = GUIAppController()
    private let globalHotKeyManager = GlobalHotKeyManager()
    private let optionDoubleTapMonitor = OptionDoubleTapMonitor()
    private let loginItemManager = LoginItemManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        registerDefaultShortcuts()
        if !CommandLine.arguments.contains("--embedded") {
            optionDoubleTapMonitor.start { [weak self] in
                self?.guiAppController.openApp()
            }
        }
        if loginItemManager.isEnabled {
            DistributedNotificationCenter.default().postNotificationName(
                LauncherNotification.loginItemConfigDidChange.name,
                object: nil,
                userInfo: nil,
                deliverImmediately: true
            )
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        optionDoubleTapMonitor.stop()
        globalHotKeyManager.unregisterAll()
    }

    private func registerDefaultShortcuts() {
        let full = globalHotKeyManager.register(.openApp) { [weak self] in
            self?.guiAppController.openApp()
        }
        let mini = globalHotKeyManager.register(.openMinichat) { [weak self] in
            self?.guiAppController.openMinichat()
        }
        if !full || !mini {
            globalHotKeyManager.unregisterAll()
            let alert = NSAlert()
            alert.messageText = "Global shortcuts unavailable"
            alert.informativeText = "Another app may be using Option-Space or Option-Shift-Space."
            alert.runModal()
            NSApp.terminate(nil)
        }
    }
}
