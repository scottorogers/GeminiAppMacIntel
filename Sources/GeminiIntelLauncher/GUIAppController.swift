
import AppKit
import Foundation

@MainActor
final class GUIAppController {
    private let notificationCenter = DistributedNotificationCenter.default()

    func openApp() {
        post(.openApp)
    }

    func openMinichat() {
        post(.openMinichat)
    }

    func openAppWithScreenshot(triggerKey: String) {
        post(.openAppWithScreenshot, userInfo: [LauncherNotificationKey.triggerKey: triggerKey])
    }

    private func post(_ notification: LauncherNotification, userInfo: [String: Any] = [:]) {
        let identifier = GeminiAppLauncherUtils.appGroupIdentifier
        if NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty {
            let url = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("GeminiIntel.app")
            guard Bundle(url: url)?.bundleIdentifier == identifier else {
                let alert = NSAlert()
                alert.messageText = "Place GeminiIntelLauncher beside GeminiIntel.app or open GeminiIntel first."
                alert.runModal()
                return
            }
            let config = NSWorkspace.OpenConfiguration()
            if notification == .openMinichat { config.arguments = ["--uitest-open-minichat"] }
            NSWorkspace.shared.openApplication(at: url, configuration: config) { _, error in
                if let error { DispatchQueue.main.async { NSAlert(error: error).runModal() } }
            }
            return
        }
        notificationCenter.postNotificationName(
            notification.name,
            object: nil,
            userInfo: userInfo,
            deliverImmediately: true
        )
    }
}
