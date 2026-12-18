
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
        notificationCenter.postNotificationName(
            notification.name,
            object: nil,
            userInfo: userInfo,
            deliverImmediately: true
        )
    }
}
