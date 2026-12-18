import AVFoundation
import ApplicationServices
import Foundation

@MainActor
final class PermissionsServiceImpl {
    func accessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func screenCaptureGranted(prompt: Bool = false) -> Bool {
        if prompt {
            return CGRequestScreenCaptureAccess()
        }
        return CGPreflightScreenCaptureAccess()
    }

    func microphoneGranted() -> Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    func cameraGranted() -> Bool {
        AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    }

    private func captureStatus(_ type: AVMediaType) -> String {
        switch AVCaptureDevice.authorizationStatus(for: type) {
        case .authorized: return "on"
        case .notDetermined: return "awaiting consent"
        case .restricted: return "restricted"
        case .denied: return "denied"
        @unknown default: return "unknown"
        }
    }

    func currentSummary() -> String {
        let ax = accessibilityTrusted(prompt: false) ? "AX:on" : "AX:off"
        let screen = screenCaptureGranted(prompt: false) ? "Screen preflight:granted" : "Screen preflight:unconfirmed"
        let mic = "Mic:" + captureStatus(.audio)
        let camera = "Camera:" + captureStatus(.video)
        return [ax, screen, mic, camera].joined(separator: " • ")
    }
}
